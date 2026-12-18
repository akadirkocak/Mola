import Foundation
import Observation

/// Günlük mola sayılarını Application Support/Mola/stats.json içinde tutar.
@Observable
final class StatsStore {
    enum Event { case taken, skipped, snoozed }

    private(set) var days: [String: DayStats] = [:]
    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let inMemory: Bool
    @ObservationIgnored private let calendar = Calendar.current

    /// `inMemory`: dosya okunmaz ve yazılmaz (testler ve görünüm dökümü için).
    init(fileURL: URL? = nil, inMemory: Bool = false) {
        self.inMemory = inMemory
        if inMemory {
            self.fileURL = URL(fileURLWithPath: "/dev/null")
            return
        }
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Mola", isDirectory: true)
            try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
            self.fileURL = base.appendingPathComponent("stats.json")
        }
        if let data = try? Data(contentsOf: self.fileURL),
           let decoded = try? JSONDecoder().decode([String: DayStats].self, from: data) {
            days = decoded
        }
    }

    static func key(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func record(_ event: Event, at date: Date = Date()) {
        let key = Self.key(for: date, calendar: calendar)
        var day = days[key] ?? DayStats(day: key)
        switch event {
        case .taken: day.taken += 1
        case .skipped: day.skipped += 1
        case .snoozed: day.snoozed += 1
        }
        days[key] = day
        save()
    }

    func stats(for date: Date) -> DayStats {
        let key = Self.key(for: date, calendar: calendar)
        return days[key] ?? DayStats(day: key)
    }

    var today: DayStats { stats(for: Date()) }

    /// Son 7 gün, eskiden yeniye. Kayıt olmayan gün sıfırlarla gelir.
    func lastSevenDays(endingAt end: Date = Date()) -> [(date: Date, stats: DayStats)] {
        (0..<7).reversed().compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: end) else { return nil }
            return (calendar.startOfDay(for: date), stats(for: date))
        }
    }

    /// En az bir mola alınan ardışık gün sayısı. Bugün henüz mola yoksa seri dünden sayılır.
    func streak(endingAt end: Date = Date()) -> Int {
        var count = 0
        var date = end
        if stats(for: date).taken == 0 {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: date) else { return 0 }
            date = yesterday
        }
        while stats(for: date).taken > 0 {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: date) else { break }
            date = previous
        }
        return count
    }

    func reset() {
        days = [:]
        save()
    }

    private func save() {
        guard !inMemory else { return }
        if let data = try? JSONEncoder().encode(days) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
