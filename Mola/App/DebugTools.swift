#if DEBUG
import AppKit
import SwiftUI

/// Yalnızca Debug derlemesinde: komut satırından kendi kendini test ve görünüm dökümü.
///   Mola --selftest            zamanlayıcı mantığını sahte saatle sınar
///   Mola --snapshot <klasör>   görünümleri PNG olarak yazar
///   Mola --sandbox --do …      gerçek pencerelerle test (bkz. runScriptIfRequested)
enum DebugTools {
    /// Pencere açmayan test kipleri: menü çubuğuna ikon koymaz.
    static let isHeadless: Bool = {
        let args = CommandLine.arguments
        return args.contains("--snapshot") || args.contains("--selftest") || args.contains("--print-language")
    }()

    /// true dönerse uygulama normal başlatılmaz.
    static func handleLaunchArguments() -> Bool {
        let args = CommandLine.arguments
        if args.contains("--print-language") {
            // Hangi dilin seçildiğini ölçmek için: Mola --print-language -AppleLanguages "(fr)"
            print("diller=\(Bundle.main.preferredLocalizations) ayarlar=\(String(localized: "Ayarlar")) göz=\(Defaults.breakTypes()[0].title) seri=\(String(localized: "\(3) gün seri")) menü=\(TimeText.menuBar(1080))")
            exit(0)
        }
        if args.contains("--selftest") {
            exit(SelfTest.run() ? 0 : 1)
        }
        if let index = args.firstIndex(of: "--snapshot"), args.count > index + 1 {
            // Ana döngüyü kilitlemeden çalışır; yoksa sistem uygulamayı "yanıt vermiyor" sayar.
            let directory = URL(fileURLWithPath: args[index + 1])
            Task { @MainActor in
                await Snapshot.run(directory: directory)
                exit(0)
            }
            return true
        }
        return false
    }

    /// Test sürücüsü. Her `--do <saniye>:<eylem>[:<değer>…]` o saniyede bir eylem yapar:
    ///   demo:<banner|popup|overlay>:<süre>   önizleme molası
    ///   real:<banner|popup|overlay>:<süre>   gerçek (istatistiğe yazan) mola; yalnız --sandbox ile
    ///   menu                                  menü çubuğu penceresini aç/kapat
    ///   settings:<sayfa>                      ayarlar penceresini o sayfada aç
    ///   click:<x>:<y>                         en üstteki pencerede (0–1, sol üstten) tıkla
    ///   strict:<0|1>, stuck, quit
    /// `--fast`: göz molası 1 dk / 6 sn, uyarı 10 sn, hareket molası kapalı (yalnız --sandbox ile).
    /// Durum saniyede bir standart çıktıya yazılır.
    static func runScriptIfRequested() {
        let args = CommandLine.arguments
        let app = AppState.shared
        let sandbox = args.contains("--sandbox")

        if sandbox, args.contains("--fast") {
            app.settings.value.breakTypes[0].intervalMinutes = 1
            app.settings.value.breakTypes[0].durationSeconds = 6
            app.settings.value.breakTypes[0].soundEnabled = false
            app.settings.value.breakTypes[1].isEnabled = false
            app.settings.value.preWarningSeconds = 10
            app.settings.value.endSoundEnabled = false
        }
        if sandbox, args.contains("--sample-stats") { Snapshot.fillSampleStats(app.stats) }

        var actions: [(time: Int, parts: [String])] = []
        for (index, arg) in args.enumerated() where arg == "--do" && args.count > index + 1 {
            let parts = args[index + 1].split(separator: ":").map(String.init)
            if let time = parts.first.flatMap(Int.init) { actions.append((time, Array(parts.dropFirst()))) }
        }
        guard !actions.isEmpty || args.contains("--log") else { return }

        var second = 0
        let timer = Timer(timeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated {
                second += 1
                for action in actions where action.time == second { perform(action.parts, sandbox: sandbox) }
                let scheduler = app.scheduler
                let session = scheduler.session
                let windows = NSApp.windows.filter { $0.isVisible && !$0.className.contains("NSStatusBarWindow") }.map {
                    "\($0.className) #\($0.windowNumber) L\($0.level.rawValue) a\(String(format: "%.1f", $0.alphaValue)) key=\($0.isKeyWindow) \(Int($0.frame.minX)),\(Int($0.frame.minY)) \(Int($0.frame.width))x\(Int($0.frame.height))"
                }
                let today = app.stats.today
                print("t=\(second) durum=\(scheduler.status) uyarı=\(scheduler.preWarning.map { "\($0.secondsLeft)" } ?? "-") kalan=\(session.map { String(format: "%.0f", $0.remaining) } ?? "-") bitti=\(session?.finished ?? false) sayaç=\(scheduler.nextBreak.map { Int(scheduler.remaining($0)) } ?? -1) ist=\(today.taken)/\(today.skipped)/\(today.snoozed) aktif=\(NSApp.isActive) öndeki=\(NSWorkspace.shared.frontmostApplication?.localizedName ?? "?") pencere=\(windows)")
                fflush(stdout)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    private static var testWindows: [NSWindow] = []

    private static func perform(_ parts: [String], sandbox: Bool) {
        let app = AppState.shared
        guard let name = parts.first else { return }
        switch name {
        case "demo", "real":
            guard parts.count > 1, let style = NotificationStyle(rawValue: parts[1]) else { return }
            let types = app.settings.value.breakTypes
            guard var type = types.first(where: { $0.category == (style == .overlay ? .movement : .eyes) }) ?? types.first else { return }
            type.style = style
            type.durationSeconds = parts.count > 2 ? Int(parts[2]) ?? 5 : 5
            type.soundEnabled = false
            if name == "real", sandbox {
                if let index = types.firstIndex(where: { $0.id == type.id }) { app.settings.value.breakTypes[index] = type }
                app.scheduler.startNow(type)
            } else {
                app.scheduler.preview(type)
            }
        case "menu":
            for window in NSApp.windows where window.className.contains("StatusBar") {
                if let button = findButton(in: window.contentView) {
                    // Buton fareyi kendi izleme döngüsünde bekler. "Bırakma" olayı önceden
                    // kuyruğa konur; yoksa "basma" olayı döngüde takılı kalır.
                    let center = button.convert(NSPoint(x: button.bounds.midX, y: button.bounds.midY), to: nil)
                    func mouse(_ type: NSEvent.EventType) -> NSEvent? {
                        NSEvent.mouseEvent(
                            with: type, location: center, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0
                        )
                    }
                    if let down = mouse(.leftMouseDown), let up = mouse(.leftMouseUp) {
                        NSApp.postEvent(up, atStart: false)
                        window.sendEvent(down)
                        print("  menu: durum çubuğu ikonuna tıklandı")
                    }
                    return
                }
            }
            print("  menu: durum çubuğu butonu bulunamadı")
        case "menuinfo":
            for window in NSApp.windows {
                let item = window.className.contains("StatusBar") ? (window.value(forKey: "statusItem") as? NSStatusItem) : nil
                print("  pencere \(window.className) görünür=\(window.isVisible) \(Int(window.frame.width))x\(Int(window.frame.height)) öğe=\(item != nil) eylem=\(String(describing: item?.button?.action)) hedef=\(item?.button?.target.map { String(describing: type(of: $0)) } ?? "-")")
            }
        case "menuopen":
            // Gerçek durum öğesinin eylemini çağırır (MenuBarExtra'nın tıklama yolu).
            for window in NSApp.windows where window.className.contains("StatusBar") {
                if let item = window.value(forKey: "statusItem") as? NSStatusItem, let button = item.button, let action = button.action {
                    NSApp.activate()
                    button.sendAction(action, to: button.target)
                    print("  menuopen: eylem gönderildi")
                    return
                }
            }
            print("  menuopen: eylemi olan durum öğesi yok")
        case "menuwindow":
            // MenuBarExtra penceresi koddan açılamıyor; aynı görünüm test penceresinde gösterilir.
            let hosting = NSHostingView(rootView: AppRoot { MenuBarView() })
            let size = hosting.fittingSize
            let panel = NSPanel(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
            )
            let effect = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
            effect.material = .popover
            effect.blendingMode = .behindWindow
            effect.state = .active
            hosting.frame = effect.bounds
            effect.addSubview(hosting)
            panel.contentView = effect
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.level = .floating
            panel.isReleasedWhenClosed = false
            if let frame = NSScreen.main?.visibleFrame {
                panel.setFrameOrigin(NSPoint(x: frame.maxX - size.width - 20, y: frame.maxY - size.height - 10))
            }
            panel.orderFrontRegardless()
            testWindows.append(panel)
        case "hidetest":
            // Test penceresini gizler ama canlı bırakır (menü paneli kapandığındaki durum).
            testWindows.forEach { $0.orderOut(nil) }
        case "settings":
            app.showSettings(parts.count > 1 ? SettingsPage(rawValue: parts[1]) : nil)
        case "click":
            guard parts.count > 2, let fx = Double(parts[1]), let fy = Double(parts[2]) else { return }
            let candidates = NSApp.windows.filter { $0.isVisible && !$0.className.contains("StatusBar") }
            guard let window = candidates.max(by: { $0.level.rawValue < $1.level.rawValue }) else {
                print("  click: pencere yok")
                return
            }
            let point = NSPoint(x: window.frame.width * fx, y: window.frame.height * (1 - fy))
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                if let event = NSEvent.mouseEvent(
                    with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0
                ) {
                    window.sendEvent(event)
                }
            }
            print("  click: \(window.className) içinde \(Int(point.x)),\(Int(point.y))")
        case "strict":
            app.settings.value.strictMode = parts.count > 1 && parts[1] == "1"
        case "stuck":
            app.debugStopTimer()
        case "quit":
            NSApp.terminate(nil)
        default:
            print("  bilinmeyen eylem: \(name)")
        }
    }

    private static func findButton(in view: NSView?) -> NSButton? {
        guard let view else { return nil }
        if let button = view as? NSButton { return button }
        for sub in view.subviews {
            if let found = findButton(in: sub) { return found }
        }
        return nil
    }
}

// MARK: - Kendi kendini test

private final class FakePresenter: BreakPresenting {
    var presented: [BreakSession] = []
    var dismissCount = 0
    var warnings: [PreWarning] = []
    var warningVisible = false
    func present(_ session: BreakSession) { presented.append(session) }
    func dismissBreak() { dismissCount += 1 }
    func showPreWarning(_ warning: PreWarning) { warnings.append(warning); warningVisible = true }
    func hidePreWarning() { warningVisible = false }
}

private struct Rig {
    let settings: SettingsStore
    let stats: StatsStore
    let scheduler: BreakScheduler
    let presenter = FakePresenter()
    var now: Date
    var idle: TimeInterval = 0

    init(configure: (inout AppSettings) -> Void = { _ in }) {
        let suite = "app.mola.selftest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        settings = SettingsStore(defaults: defaults)
        var value = settings.value
        configure(&value)
        settings.value = value
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("mola-selftest-\(UUID().uuidString).json")
        stats = StatsStore(fileURL: file)
        // Çarşamba 10:00, yerel saat
        var parts = DateComponents()
        parts.year = 2026; parts.month = 12; parts.day = 16; parts.hour = 10
        now = Calendar.current.date(from: parts)!
        scheduler = BreakScheduler(settings: settings, stats: stats, defaults: defaults, now: now)
        scheduler.presenter = presenter
    }

    var eye: BreakType { settings.value.breakTypes[0] }
    var move: BreakType { settings.value.breakTypes[1] }
    /// Sahte saatin gününe ait sayılar.
    var day: DayStats { stats.stats(for: now) }

    /// Saati saniye saniye ilerletir.
    mutating func run(_ seconds: Int) {
        for _ in 0..<seconds {
            now.addTimeInterval(1)
            let idleNow = idle
            scheduler.idleProvider = { idleNow }
            scheduler.tick(now: now)
        }
    }
}

enum SelfTest {
    private static var failures = 0
    private static var checks = 0

    private static func check(_ condition: Bool, _ what: String) {
        checks += 1
        if condition {
            print("  ok    \(what)")
        } else {
            failures += 1
            print("  HATA  \(what)")
        }
    }

    static func run() -> Bool {
        print("1) Göz molası 20. dakikada, uyarı 30 sn önce")
        var r = Rig()
        r.run(1169)
        check(r.presenter.warnings.isEmpty, "1169. saniyede uyarı yok")
        r.run(1)
        check(r.presenter.warningVisible && r.presenter.warnings.first?.type.id == r.eye.id, "1170. saniyede uyarı")
        r.run(29)
        check(r.presenter.presented.isEmpty, "1199. saniyede mola yok")
        r.run(1)
        check(r.presenter.presented.count == 1 && r.presenter.presented[0].type.id == r.eye.id, "1200. saniyede göz molası")
        check(!r.presenter.warningVisible, "mola başlayınca uyarı kapanır")

        print("2) Mola süresi dolunca: alındı + 3 sn 'Molan bitti'")
        r.run(19)
        check(r.scheduler.session?.finished == false, "19. saniyede sürüyor")
        r.run(1)
        check(r.scheduler.session?.finished == true, "20. saniyede bitti")
        check(r.day.taken == 1, "alınan = 1")
        r.run(3)
        check(r.scheduler.session == nil && r.presenter.dismissCount == 1, "3 sn sonra pencere kapanır")
        check(r.scheduler.remaining(r.eye) > 1190, "göz sayacı sıfırlandı")

        print("3) Atla / ertele / bitir")
        r = Rig()
        r.run(1200)
        r.scheduler.end(.skipped, now: r.now)
        check(r.day.skipped == 1 && r.scheduler.session == nil, "atla: atlanan = 1")
        check(r.scheduler.remaining(r.eye) == 1200, "atla: sayaç sıfırlandı")
        r.run(1200)
        r.scheduler.end(.snoozed(minutes: 5), now: r.now)
        check(r.day.snoozed == 1, "ertele: ertelenen = 1")
        check(r.scheduler.remaining(r.eye) == 300, "ertele: 5 dk sonra tekrar")
        r.run(300)
        check(r.presenter.presented.count == 3, "ertelenen mola 5 dk sonra geldi")
        r.scheduler.end(.finishedEarly, now: r.now)
        check(r.day.taken == 1 && r.scheduler.session?.finished == true, "bitir: alınan = 1")

        print("4) Strict mode")
        r = Rig { $0.strictMode = true }
        r.run(1200)
        r.scheduler.end(.skipped, now: r.now)
        r.scheduler.end(.snoozed(minutes: 5), now: r.now)
        r.scheduler.end(.finishedEarly, now: r.now)
        check(r.scheduler.session != nil && r.scheduler.session?.finished == false, "atla/ertele/bitir yok sayılır")
        check(r.day.skipped == 0 && r.day.snoozed == 0, "istatistik değişmez")
        r.scheduler.pause(for: 1800, now: r.now)
        check(r.scheduler.session != nil, "duraklat molayı kesmez")
        r.run(20)
        check(r.scheduler.session?.finished == true, "süre dolunca biter")

        print("5) İki mola denk gelirse uzun olan")
        r = Rig {
            $0.breakTypes[0].intervalMinutes = 10
            $0.breakTypes[1].intervalMinutes = 10
        }
        r.run(600)
        check(r.presenter.presented.count == 1 && r.presenter.presented[0].type.id == r.move.id, "hareket molası gösterilir")
        check(r.scheduler.remaining(r.eye) == 600, "göz sayacı sıfırlanır")
        r = Rig {
            $0.breakTypes[0].intervalMinutes = 10
            $0.breakTypes[1].intervalMinutes = 11
            $0.breakTypes[1].durationSeconds = 30
        }
        r.run(600)
        check(r.presenter.presented.first?.type.id == r.move.id, "40 sn arayla denk gelirse yine uzun olan")
        r.run(33)
        check(r.scheduler.session == nil && r.scheduler.remaining(r.eye) == 600, "uzun mola bitince kısa olan da sıfır")

        print("6) Boşta kalma")
        r = Rig()
        r.run(600)
        r.idle = 130
        r.run(1)
        check(r.scheduler.remaining(r.eye) == 1200, "130 sn boşta: göz sıfırlanır (eşik 120)")
        check(r.scheduler.remaining(r.move) == 3000 - 601, "130 sn boşta: hareket devam (eşik 300)")
        r.idle = 300
        r.run(1)
        check(r.scheduler.remaining(r.move) == 3000, "300 sn boşta: hareket sıfırlanır")
        r = Rig { $0.idleDetectionEnabled = false }
        r.idle = 5000
        r.run(600)
        check(r.scheduler.remaining(r.eye) == 600, "algılama kapalıyken sayaç işler")

        print("7) Kilit / uyku")
        r = Rig()
        r.run(600)
        r.scheduler.isAwayProvider = { true }
        r.scheduler.awayBegan(now: r.now)
        r.run(30)
        check(r.scheduler.remaining(r.eye) == 600 && r.scheduler.status == .away, "uzaktayken sayaç durur")
        r.scheduler.isAwayProvider = { false }
        r.scheduler.awayEnded(duration: 30, now: r.now)
        r.run(1)
        check(r.scheduler.remaining(r.eye) == 1199, "30 sn uzakta: göz sıfırlanır")
        check(r.scheduler.remaining(r.move) == 3000 - 601, "30 sn uzakta: hareket kaldığı yerden")
        r.scheduler.awayEnded(duration: 400, now: r.now)
        check(r.scheduler.remaining(r.move) == 3000, "400 sn uzakta: hareket de sıfırlanır")
        r = Rig()
        r.run(1200)
        r.scheduler.awayBegan(now: r.now)
        check(r.scheduler.session == nil && r.day.taken == 1, "molada kilit: alındı sayılır")
        r = Rig()
        r.run(600)
        r.now.addTimeInterval(3600)
        r.scheduler.tick(now: r.now)
        check(r.scheduler.remaining(r.eye) == 1200 && r.presenter.presented.isEmpty, "1 saatlik boşluk: mola fırlamaz, sayaç sıfır")

        print("8) Duraklat")
        r = Rig()
        r.scheduler.pause(for: 1800, now: r.now)
        r.run(1799)
        check(r.presenter.presented.isEmpty && r.presenter.warnings.isEmpty, "30 dk boyunca mola yok")
        if case .paused = r.scheduler.status {} else { check(false, "durum: duraklatıldı") }
        r.run(1201)
        check(r.presenter.presented.count == 1, "duraklatma bitince 20 dk sonra mola")
        r = Rig()
        r.scheduler.pauseUntilTomorrow(now: r.now)
        check(r.scheduler.pausedUntil.map { Calendar.current.component(.hour, from: $0) } == 0, "yarına kadar: gece yarısı")
        r.scheduler.resume(now: r.now)
        check(r.scheduler.status == .running, "devam et")

        print("9) Çalışma saatleri")
        r = Rig { $0.workHoursEnabled = true }   // Pzt–Cum 08–18, saat 10:00
        r.run(1200)
        check(r.presenter.presented.count == 1, "çalışma saatinde mola gelir")
        r = Rig {
            $0.workHoursEnabled = true
            for i in $0.workHours.indices { $0.workHours[i].endMinutes = 9 * 60 }
        }
        r.run(1300)
        check(r.presenter.presented.isEmpty && r.scheduler.status == .outsideWorkHours, "saat dışında mola yok")
        var s = AppSettings()
        s.workHoursEnabled = true
        var parts = DateComponents()
        parts.year = 2026; parts.month = 12; parts.day = 19; parts.hour = 10   // Cumartesi
        check(!s.isWithinWorkHours(Calendar.current.date(from: parts)!), "cumartesi kapalı")
        parts.day = 18; parts.hour = 17; parts.minute = 59
        check(s.isWithinWorkHours(Calendar.current.date(from: parts)!), "cuma 17:59 açık")
        parts.hour = 18; parts.minute = 0
        check(!s.isWithinWorkHours(Calendar.current.date(from: parts)!), "cuma 18:00 kapalı")

        print("10) Uyarıdan erteleme, önizleme, egzersiz sırası")
        r = Rig()
        r.run(1180)
        r.scheduler.snoozeUpcoming(minutes: 5, now: r.now)
        check(r.scheduler.remaining(r.eye) == 300 && r.day.snoozed == 1, "uyarıdan 5 dk ertele")
        r = Rig()
        r.run(100)
        r.scheduler.preview(r.move, now: r.now)
        check(r.scheduler.session?.isPreview == true, "önizleme açılır")
        r.scheduler.end(.cancelled, now: r.now)
        check(r.day.taken == 0 && r.scheduler.remaining(r.eye) == 1100, "önizleme istatistiği ve sayacı etkilemez")
        var seen: [UUID] = []
        for _ in 0..<4 {
            r.scheduler.preview(r.eye, now: r.now)
            if let id = r.scheduler.session?.exercise?.id { seen.append(id) }
            r.scheduler.end(.cancelled, now: r.now)
        }
        check(Set(seen).count == 4, "4 göz molasında 4 farklı öneri")

        print("11) Seri")
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("mola-selftest-\(UUID().uuidString).json")
        let stats = StatsStore(fileURL: file)
        let today = Date()
        let day: (Int) -> Date = { Calendar.current.date(byAdding: .day, value: -$0, to: today)! }
        check(stats.streak() == 0, "kayıt yokken 0")
        stats.record(.taken, at: day(1)); stats.record(.taken, at: day(2)); stats.record(.skipped, at: day(3))
        check(stats.streak() == 2, "dün + önceki gün = 2 (bugün henüz yok)")
        stats.record(.taken, at: today)
        check(stats.streak() == 3, "bugün de alınınca 3")
        check(stats.lastSevenDays().count == 7, "son 7 gün 7 satır")
        let reloaded = StatsStore(fileURL: file)
        check(reloaded.today.taken == 1, "dosyadan geri okunur")

        print("12) Dil değişimi")
        var german = Defaults.settings()
        german.breakTypes[0].title = "Augenpause"
        german.breakTypes[1].title = "Hareket molası"
        german.exercises[0].text = "Schau auf einen Punkt, der mindestens 6 Meter entfernt ist."
        german.exercises[1].text = "Kendi yazdığım öneri"
        german.exercises[2].text = "Close your eyes and let them rest."
        let fixed = Defaults.relocalized(german)
        let fresh = Defaults.settings()
        check(fixed.breakTypes[0].title == fresh.breakTypes[0].title, "Almanca varsayılan başlık şu anki dile döner")
        check(fixed.breakTypes[1].title == fresh.breakTypes[1].title, "Türkçe varsayılan başlık şu anki dile döner")
        check(fixed.exercises[0].text == fresh.exercises[0].text, "varsayılan öneri şu anki dile döner")
        check(fixed.exercises[1].text == "Kendi yazdığım öneri", "elle yazılan metin aynen kalır")
        check(fixed.exercises[2].text == fresh.exercises[2].text, "İngilizce varsayılan öneri şu anki dile döner")

        print(failures == 0 ? "SONUÇ: \(checks) kontrolün hepsi geçti" : "SONUÇ: \(failures)/\(checks) kontrol HATALI")
        return failures == 0
    }
}

// MARK: - Görünüm dökümü

enum Snapshot {
    static func run(directory: URL) async {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let app = AppState.shared
        let scheduler = app.scheduler

        fillSampleStats(app.stats)

        // Göz molasına 25 sn kala: "Mola yaklaşıyor" uyarısı da etkin
        var now = Date()
        scheduler.tick(now: now)
        for _ in 0..<1175 {
            now.addTimeInterval(1)
            scheduler.tick(now: now)
        }

        for scheme in [ColorScheme.light, .dark] {
            let tag = scheme == .dark ? "dark" : "light"
            await write(MenuBarView().background(.background), size: nil, scheme: scheme, to: directory, name: "menu-\(tag)")
            for page in SettingsPage.allCases {
                await write(SettingsDetailPreview(page: page), size: CGSize(width: 680, height: 760), scheme: scheme, to: directory, name: "settings-\(page.rawValue)-\(tag)")
            }
        }

        await write(SettingsView(), size: CGSize(width: 900, height: 680), scheme: .dark, to: directory, name: "settings-window-dark")
        await write(PreWarningDemo().background(Color(hex: 0x1B1F3A)), size: CGSize(width: 390, height: 100), scheme: .dark, to: directory, name: "prewarning")

        let types = app.settings.value.breakTypes
        let exercises = app.settings.value.exercises
        for type in types.prefix(2) {
            let session = BreakSession(type: type, exercise: exercises.first { $0.category == type.category }, isPreview: false, strict: false)
            session.remaining = session.total * 0.62
            let backdrop = LinearGradient(colors: [Color(hex: 0x1B1F3A), Color(hex: 0x2A2440)], startPoint: .top, endPoint: .bottom)
            await write(PopupBreakView(session: session).background(backdrop), size: CGSize(width: 380, height: 520), scheme: .dark, to: directory, name: "popup-\(type.category.rawValue)")
            await write(BannerBreakView(session: session).background(backdrop), size: CGSize(width: 420, height: 150), scheme: .dark, to: directory, name: "banner-\(type.category.rawValue)")
            await write(OverlayBreakView(session: session).background(backdrop), size: CGSize(width: 1440, height: 900), scheme: .dark, to: directory, name: "overlay-\(type.category.rawValue)")
        }
        if let type = types.first {
            let done = BreakSession(type: type, exercise: nil, isPreview: false, strict: false)
            done.remaining = 0
            done.finished = true
            await write(PopupBreakView(session: done).background(Color(hex: 0x1B1F3A)), size: CGSize(width: 380, height: 520), scheme: .dark, to: directory, name: "popup-finished")
            let strict = BreakSession(type: type, exercise: exercises.first, isPreview: false, strict: true)
            await write(PopupBreakView(session: strict).background(Color(hex: 0x1B1F3A)), size: CGSize(width: 380, height: 520), scheme: .dark, to: directory, name: "popup-strict")
        }
        print("Dökümler: \(directory.path)")
    }

    /// Örnek istatistik: son 7 gün.
    static func fillSampleStats(_ stats: StatsStore) {
        let sample: [(Int, Int, Int)] = [(9, 2, 1), (12, 1, 2), (7, 3, 0), (0, 0, 0), (11, 0, 1), (14, 2, 2), (6, 1, 1)]
        for (offset, counts) in sample.enumerated() {
            let date = Calendar.current.date(byAdding: .day, value: -(6 - offset), to: Date())!
            for _ in 0..<counts.0 { stats.record(.taken, at: date) }
            for _ in 0..<counts.1 { stats.record(.skipped, at: date) }
            for _ in 0..<counts.2 { stats.record(.snoozed, at: date) }
        }
    }

    private static func write<V: View>(_ view: V, size: CGSize?, scheme: ColorScheme, to directory: URL, name: String) async {
        let root = AppRoot { view.environment(\.colorScheme, scheme) }
        let hosting = NSHostingView(rootView: root)
        let finalSize = size ?? hosting.fittingSize
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: finalSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.contentView = hosting
        hosting.frame = NSRect(origin: .zero, size: finalSize)
        hosting.layoutSubtreeIfNeeded()
        // onAppear animasyonları otursun
        try? await Task.sleep(for: .milliseconds(900))
        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: directory.appendingPathComponent("\(name).png"))
        }
    }
}

/// "Mola yaklaşıyor" uyarısının dökümü (zamanlayıcı o anda uyarı vermiyor olabilir).
private struct PreWarningDemo: View {
    var body: some View { PreWarningView() }
}

/// Ayarlar sayfasının kenar çubuğu olmadan tek başına dökümü.
private struct SettingsDetailPreview: View {
    var page: SettingsPage

    var body: some View {
        Group {
            switch page {
            case .general: GeneralSettingsPage()
            case .breaks: BreaksSettingsPage()
            case .workHours: WorkHoursSettingsPage()
            case .exercises: ExercisesSettingsPage()
            case .statistics: StatisticsSettingsPage()
            case .system: SystemSettingsPage()
            case .about: AboutSettingsPage()
            }
        }
        .background(.background)
    }
}
#endif
