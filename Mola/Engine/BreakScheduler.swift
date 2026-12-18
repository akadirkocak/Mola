import Foundation
import Observation

/// Molayı ekranda gösteren taraf (pencereler). Testte sahte bir nesneyle değiştirilir.
protocol BreakPresenting: AnyObject {
    func present(_ session: BreakSession)
    func dismissBreak()
    func showPreWarning(_ warning: PreWarning)
    func hidePreWarning()
}

/// Bütün mola sayaçlarını yönetir. Saat dışarıdan verilir (`tick(now:)`), böylece test edilebilir.
@Observable
final class BreakScheduler {
    enum Status: Equatable {
        case running
        case paused(until: Date)
        case outsideWorkHours
        case away
        case inBreak
        case noBreaks
    }

    enum Outcome {
        case completed          // süre doldu
        case finishedEarly      // "Bitir"
        case skipped            // "Atla"
        case snoozed(minutes: Int)
        case interrupted        // ekran kilitlendi / uyku
        case cancelled          // duraklatma, önizleme kapatma
    }

    /// İki mola bu kadar saniye içinde denk gelirse tek mola sayılır.
    static let coincidenceWindow: TimeInterval = 60
    /// İki tık arası bu kadar açılırsa (kaçan uyku) uzakta geçmiş sayılır.
    static let gapThreshold: TimeInterval = 30
    static let finishDisplaySeconds: TimeInterval = 3

    private(set) var status: Status = .running
    private(set) var session: BreakSession?
    private(set) var preWarning: PreWarning?
    private(set) var pausedUntil: Date?
    /// Mola türü başına, son moladan beri geçen aktif süre (saniye).
    private(set) var elapsed: [UUID: TimeInterval] = [:]

    @ObservationIgnored let settings: SettingsStore
    @ObservationIgnored let stats: StatsStore
    @ObservationIgnored weak var presenter: BreakPresenting?
    @ObservationIgnored var idleProvider: () -> TimeInterval = { 0 }
    @ObservationIgnored var isAwayProvider: () -> Bool = { false }
    @ObservationIgnored var playSound: (String) -> Void = { _ in }

    @ObservationIgnored private let defaults: KeyValueStore
    @ObservationIgnored private var lastTick: Date
    @ObservationIgnored private var finishDeadline: Date?
    @ObservationIgnored private var exerciseBag: [ExerciseCategory: [UUID]] = [:]
    @ObservationIgnored private var lastExercise: [ExerciseCategory: UUID] = [:]

    private static let pauseKey = "pausedUntil"

    init(settings: SettingsStore, stats: StatsStore, defaults: KeyValueStore = UserDefaults.standard, now: Date = Date()) {
        self.settings = settings
        self.stats = stats
        self.defaults = defaults
        lastTick = now
        let stored = defaults.double(forKey: Self.pauseKey)
        if stored > now.timeIntervalSince1970 {
            let until = Date(timeIntervalSince1970: stored)
            pausedUntil = until
            status = .paused(until: until)
        }
    }

    // MARK: - Okuma

    var enabledTypes: [BreakType] { settings.enabledBreakTypes }

    func remaining(_ type: BreakType) -> TimeInterval {
        max(0, type.interval - (elapsed[type.id] ?? 0))
    }

    func progress(_ type: BreakType) -> Double {
        min(1, max(0, (elapsed[type.id] ?? 0) / type.interval))
    }

    /// Sıradaki mola: kalan süresi en az olan.
    var nextBreak: BreakType? {
        enabledTypes.min { remaining($0) < remaining($1) }
    }

    /// `lead` saniye içinde başlayacak mola. Yakın denk gelenlerden uzun olan seçilir.
    func candidate(within lead: TimeInterval) -> (type: BreakType, secondsLeft: TimeInterval)? {
        guard let first = nextBreak else { return nil }
        let left = remaining(first)
        guard left <= lead else { return nil }
        let pool = enabledTypes.filter { remaining($0) <= left + Self.coincidenceWindow }
        guard let chosen = pool.max(by: { $0.duration < $1.duration }) else { return nil }
        return (chosen, left)
    }

    // MARK: - Tık

    func tick(now: Date = Date()) {
        let delta = max(0, now.timeIntervalSince(lastTick))
        lastTick = now

        if let session {
            tickSession(session, now: now)
            return
        }

        if let until = pausedUntil {
            if now >= until {
                clearPause()
                resetAll()
            } else {
                setStatus(.paused(until: until))
                setPreWarning(nil)
                return
            }
        }

        if isAwayProvider() {
            setStatus(.away)
            setPreWarning(nil)
            return
        }

        guard settings.value.isWithinWorkHours(now) else {
            setStatus(.outsideWorkHours)
            setPreWarning(nil)
            resetAll()
            return
        }

        let types = enabledTypes
        guard !types.isEmpty else {
            setStatus(.noBreaks)
            setPreWarning(nil)
            return
        }
        setStatus(.running)

        if delta > Self.gapThreshold {
            // Bildirim gelmeden atlanan süre (ör. kaçan uyku): uzakta geçmiş say.
            applyAway(duration: delta)
            return
        }

        let idle = settings.value.idleDetectionEnabled ? idleProvider() : 0
        for type in types {
            if settings.value.idleDetectionEnabled, idle >= idleThreshold(for: type) {
                elapsed[type.id] = 0
            } else {
                elapsed[type.id, default: 0] += delta
            }
        }

        if let due = candidate(within: 0) {
            start(due.type, now: now)
            return
        }

        if settings.value.preWarningEnabled,
           let soon = candidate(within: TimeInterval(settings.value.preWarningSeconds)) {
            setPreWarning(PreWarning(type: soon.type, secondsLeft: Int(soon.secondsLeft.rounded(.up))))
        } else {
            setPreWarning(nil)
        }
    }

    /// Boşta kalma, mola süresi kadar ama en az `idleMinimumSeconds` sürmeli.
    func idleThreshold(for type: BreakType) -> TimeInterval {
        max(type.duration, TimeInterval(settings.value.idleMinimumSeconds))
    }

    private func tickSession(_ session: BreakSession, now: Date) {
        setStatus(.inBreak)
        if session.finished {
            if let deadline = finishDeadline, now >= deadline { closeSession() }
            return
        }
        session.update(now: now)
        // Tık birkaç milisaniye erken gelebilir; mola bir saniye uzamasın.
        if session.remaining <= 0.15 { end(.completed, now: now) }
    }

    // MARK: - Mola başlat / bitir

    /// Menüdeki "Şimdi mola ver".
    func startNow(_ type: BreakType? = nil, now: Date = Date()) {
        guard session == nil, let type = type ?? nextBreak else { return }
        clearPause()
        start(type, now: now)
    }

    /// Ayarlardaki "Dene": istatistik ve sayaçlar etkilenmez.
    func preview(_ type: BreakType, now: Date = Date()) {
        if session != nil { end(.cancelled, now: now) }
        begin(type, isPreview: true, now: now)
    }

    private func start(_ type: BreakType, now: Date) {
        // Aynı ana denk gelen daha kısa molaların sayacı sıfırlanır.
        for other in enabledTypes where other.id != type.id {
            if remaining(other) <= Self.coincidenceWindow, other.duration <= type.duration {
                elapsed[other.id] = 0
            }
        }
        begin(type, isPreview: false, now: now)
    }

    private func begin(_ type: BreakType, isPreview: Bool, now: Date) {
        setPreWarning(nil)
        let new = BreakSession(
            type: type,
            exercise: pickExercise(for: type.category),
            isPreview: isPreview,
            strict: settings.value.strictMode && !isPreview,
            now: now
        )
        session = new
        finishDeadline = nil
        setStatus(.inBreak)
        if type.soundEnabled { playSound(type.soundName) }
        presenter?.present(new)
    }

    /// Molayı sonlandırır. Strict mode'da atla / ertele / bitir yok sayılır.
    func end(_ outcome: Outcome, now: Date = Date()) {
        guard let session, !session.finished else { return }
        let type = session.type

        if session.strict {
            switch outcome {
            case .skipped, .snoozed, .finishedEarly: return
            default: break
            }
        }

        if session.isPreview {
            switch outcome {
            case .completed, .finishedEarly: showFinished(session, now: now)
            default: closeSession()
            }
            return
        }

        switch outcome {
        case .completed, .finishedEarly:
            stats.record(.taken, at: now)
            resetAfterBreak(type)
            showFinished(session, now: now)
        case .interrupted:
            stats.record(.taken, at: now)
            resetAfterBreak(type)
            closeSession()
        case .skipped:
            stats.record(.skipped, at: now)
            elapsed[type.id] = 0
            closeSession()
        case .snoozed(let minutes):
            stats.record(.snoozed, at: now)
            elapsed[type.id] = max(0, type.interval - TimeInterval(minutes * 60))
            closeSession()
        case .cancelled:
            closeSession()
        }
    }

    /// "Mola yaklaşıyor" uyarısındaki ertele: yakındaki bütün molalar en az `minutes` dakika ileri atılır.
    func snoozeUpcoming(minutes: Int, now: Date = Date()) {
        guard session == nil, preWarning != nil, !settings.value.strictMode else { return }
        let delay = TimeInterval(minutes * 60)
        for type in enabledTypes where remaining(type) < delay {
            elapsed[type.id] = max(0, type.interval - delay)
        }
        stats.record(.snoozed, at: now)
        setPreWarning(nil)
    }

    private func showFinished(_ session: BreakSession, now: Date) {
        session.remaining = 0
        session.finished = true
        finishDeadline = now.addingTimeInterval(Self.finishDisplaySeconds)
        if settings.value.endSoundEnabled { playSound(settings.value.endSoundName) }
    }

    private func closeSession() {
        session = nil
        finishDeadline = nil
        presenter?.dismissBreak()
        setStatus(.running)
    }

    /// Alınan mola, kendisinden kısa (veya eşit) molaların da yerine geçer.
    private func resetAfterBreak(_ type: BreakType) {
        for other in enabledTypes where other.duration <= type.duration {
            elapsed[other.id] = 0
        }
        elapsed[type.id] = 0
    }

    // MARK: - Duraklat

    func pause(for seconds: TimeInterval, now: Date = Date()) {
        pause(until: now.addingTimeInterval(seconds), now: now)
    }

    func pauseUntilTomorrow(now: Date = Date()) {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
        pause(until: tomorrow, now: now)
    }

    func pause(until date: Date, now: Date = Date()) {
        // Strict mode'da süren mola iptal edilemez; duraklatma mola bitince geçerli olur.
        if let session, !session.strict { end(.cancelled, now: now) }
        pausedUntil = date
        defaults.set(date.timeIntervalSince1970, forKey: Self.pauseKey)
        setPreWarning(nil)
        if session == nil { setStatus(.paused(until: date)) }
    }

    func resume(now: Date = Date()) {
        clearPause()
        resetAll()
        lastTick = now
        setStatus(.running)
    }

    private func clearPause() {
        pausedUntil = nil
        defaults.removeObject(forKey: Self.pauseKey)
    }

    // MARK: - Uzakta (kilit / uyku)

    func awayBegan(now: Date = Date()) {
        if let session {
            // Mola sırasında ekran kilitlendi: mola alınmış sayılır.
            if !session.finished, !session.isPreview {
                stats.record(.taken, at: now)
                resetAfterBreak(session.type)
            }
            closeSession()
        }
        setPreWarning(nil)
        setStatus(.away)
    }

    func awayEnded(duration: TimeInterval, now: Date = Date()) {
        applyAway(duration: duration)
        lastTick = now
    }

    /// Uzakta geçen süre bir molanın süresini karşılıyorsa o molanın sayacı sıfırlanır.
    private func applyAway(duration: TimeInterval) {
        for type in enabledTypes where duration >= type.duration {
            elapsed[type.id] = 0
        }
    }

    // MARK: - Yardımcılar

    func resetAll() {
        if !elapsed.isEmpty { elapsed = [:] }
    }

    private func setStatus(_ new: Status) {
        if status != new { status = new }
    }

    private func setPreWarning(_ new: PreWarning?) {
        guard preWarning != new else { return }
        preWarning = new
        if let new {
            presenter?.showPreWarning(new)
        } else {
            presenter?.hidePreWarning()
        }
    }

    /// Her seferinde farklı öneri: gruptaki hepsi gösterilmeden tekrar etmez.
    private func pickExercise(for category: ExerciseCategory) -> Exercise? {
        let pool = settings.exercises(in: category).filter(\.isEnabled)
        guard !pool.isEmpty else { return nil }
        var bag = (exerciseBag[category] ?? []).filter { id in pool.contains { $0.id == id } }
        if bag.isEmpty {
            bag = pool.map(\.id).shuffled()
            // Yeni tur, bir öncekinin son önerisiyle başlamasın.
            if bag.count > 1, bag.last == lastExercise[category] { bag.swapAt(0, bag.count - 1) }
        }
        let id = bag.removeLast()
        exerciseBag[category] = bag
        lastExercise[category] = id
        return pool.first { $0.id == id }
    }
}
