import Foundation

/// Molanın ekranda nasıl gösterileceği.
nonisolated enum NotificationStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case banner, popup, overlay
    var id: String { rawValue }
}

/// Egzersiz önerilerinin grubu. Her mola türü bir gruba bağlıdır.
nonisolated enum ExerciseCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case eyes, movement, general
    var id: String { rawValue }
}

/// Mola türünün renk teması.
nonisolated enum ColorTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case ocean, sunset, violet, mint, rose, amber
    var id: String { rawValue }
}

nonisolated struct BreakType: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    var isEnabled = true
    var title: String
    var message: String
    var intervalMinutes: Int
    var durationSeconds: Int
    var style: NotificationStyle = .popup
    var soundEnabled = true
    var soundName = "Glass"
    var theme: ColorTheme = .violet
    var symbol = "sparkles"
    var category: ExerciseCategory = .general
    var isBuiltIn = false

    var interval: TimeInterval { TimeInterval(max(1, intervalMinutes) * 60) }
    var duration: TimeInterval { TimeInterval(max(5, durationSeconds)) }
}

nonisolated struct Exercise: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    var category: ExerciseCategory
    var text: String
    var symbol: String
    var isEnabled = true
}

/// Bir günün çalışma saatleri. `weekday`: Calendar ile aynı (1 = Pazar … 7 = Cumartesi).
nonisolated struct DaySchedule: Codable, Identifiable, Hashable, Sendable {
    var weekday: Int
    var isEnabled: Bool
    var startMinutes: Int
    var endMinutes: Int
    var id: Int { weekday }
}

nonisolated struct AppSettings: Codable, Equatable, Sendable {
    var breakTypes: [BreakType] = []
    var exercises: [Exercise] = []

    var showDockIcon = false
    var showMenuBarCountdown = true

    var preWarningEnabled = true
    var preWarningSeconds = 30
    var strictMode = false

    var endSoundEnabled = true
    var endSoundName = "Glass"

    var reduceAnimations = false

    var idleDetectionEnabled = true
    /// Boşta kalma en az bu kadar sürmeli (saniye). Kısa göz molasında okurken
    /// sayacın sürekli sıfırlanmasını önler.
    var idleMinimumSeconds = 120

    var workHoursEnabled = false
    var workHours: [DaySchedule] = AppSettings.defaultWorkHours

    static let defaultWorkHours: [DaySchedule] = (1...7).map { day in
        DaySchedule(weekday: day, isEnabled: (2...6).contains(day), startMinutes: 8 * 60, endMinutes: 18 * 60)
    }

    init() {}

    // Sonradan eklenen alanlar eski kayıtları bozmasın diye eksik alan = varsayılan.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        breakTypes = try c.decodeIfPresent([BreakType].self, forKey: .breakTypes) ?? d.breakTypes
        exercises = try c.decodeIfPresent([Exercise].self, forKey: .exercises) ?? d.exercises
        showDockIcon = try c.decodeIfPresent(Bool.self, forKey: .showDockIcon) ?? d.showDockIcon
        showMenuBarCountdown = try c.decodeIfPresent(Bool.self, forKey: .showMenuBarCountdown) ?? d.showMenuBarCountdown
        preWarningEnabled = try c.decodeIfPresent(Bool.self, forKey: .preWarningEnabled) ?? d.preWarningEnabled
        preWarningSeconds = try c.decodeIfPresent(Int.self, forKey: .preWarningSeconds) ?? d.preWarningSeconds
        strictMode = try c.decodeIfPresent(Bool.self, forKey: .strictMode) ?? d.strictMode
        endSoundEnabled = try c.decodeIfPresent(Bool.self, forKey: .endSoundEnabled) ?? d.endSoundEnabled
        endSoundName = try c.decodeIfPresent(String.self, forKey: .endSoundName) ?? d.endSoundName
        reduceAnimations = try c.decodeIfPresent(Bool.self, forKey: .reduceAnimations) ?? d.reduceAnimations
        idleDetectionEnabled = try c.decodeIfPresent(Bool.self, forKey: .idleDetectionEnabled) ?? d.idleDetectionEnabled
        idleMinimumSeconds = try c.decodeIfPresent(Int.self, forKey: .idleMinimumSeconds) ?? d.idleMinimumSeconds
        workHoursEnabled = try c.decodeIfPresent(Bool.self, forKey: .workHoursEnabled) ?? d.workHoursEnabled
        workHours = try c.decodeIfPresent([DaySchedule].self, forKey: .workHours) ?? d.workHours
    }

    func isWithinWorkHours(_ date: Date, calendar: Calendar = .current) -> Bool {
        guard workHoursEnabled else { return true }
        let parts = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let day = workHours.first(where: { $0.weekday == parts.weekday }), day.isEnabled else { return false }
        let minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        return minutes >= day.startMinutes && minutes < day.endMinutes
    }
}

/// Bir günün mola sayıları. `day`: yyyy-MM-dd (yerel saat).
nonisolated struct DayStats: Codable, Identifiable, Hashable, Sendable {
    var day: String
    var taken = 0
    var skipped = 0
    var snoozed = 0
    var id: String { day }
}
