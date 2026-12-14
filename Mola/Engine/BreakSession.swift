import Foundation
import Observation

/// Ekranda gösterilen tek bir mola.
@Observable
final class BreakSession: Identifiable {
    let id = UUID()
    let type: BreakType
    let exercise: Exercise?
    let total: TimeInterval
    /// Ayarlardaki "Dene" ile açıldı: istatistik ve sayaçlar etkilenmez.
    let isPreview: Bool
    let strict: Bool
    private(set) var endDate: Date
    var remaining: TimeInterval
    /// Süre doldu, "Molan bitti" gösteriliyor.
    var finished = false

    init(type: BreakType, exercise: Exercise?, isPreview: Bool, strict: Bool, now: Date = Date()) {
        self.type = type
        self.exercise = exercise
        self.isPreview = isPreview
        self.strict = strict
        total = type.duration
        remaining = type.duration
        endDate = now.addingTimeInterval(type.duration)
    }

    var progress: Double { total > 0 ? min(1, max(0, 1 - remaining / total)) : 1 }

    func update(now: Date) {
        remaining = max(0, endDate.timeIntervalSince(now))
    }
}

/// "Mola yaklaşıyor" uyarısının durumu.
struct PreWarning: Equatable {
    var type: BreakType
    var secondsLeft: Int
}
