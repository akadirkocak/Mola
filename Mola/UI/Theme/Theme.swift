import SwiftUI

extension Color {
    nonisolated init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

extension ColorTheme {
    /// Gradyanın üç durağı: koyu → canlı → açık.
    var colors: [Color] {
        switch self {
        case .ocean: [Color(hex: 0x2B5CFF), Color(hex: 0x12B5F5), Color(hex: 0x35E8C8)]
        case .sunset: [Color(hex: 0xFF9A3D), Color(hex: 0xFF4D7E), Color(hex: 0xD63FE0)]
        case .violet: [Color(hex: 0x6A35F0), Color(hex: 0x4A6CFF), Color(hex: 0xC14DFF)]
        case .mint: [Color(hex: 0x0FA97C), Color(hex: 0x24D3B5), Color(hex: 0x8BE86B)]
        case .rose: [Color(hex: 0xFF5C9D), Color(hex: 0xC64BFF), Color(hex: 0x7558FF)]
        case .amber: [Color(hex: 0xFFC233), Color(hex: 0xFF8A3D), Color(hex: 0xFF4F5E)]
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var angular: AngularGradient {
        AngularGradient(colors: colors + [colors[0]], center: .center)
    }

    var primary: Color { colors[0] }
    var accent: Color { colors[1] }
    var glow: Color { colors[1] }

    var name: LocalizedStringResource {
        switch self {
        case .ocean: "Okyanus"
        case .sunset: "Gün batımı"
        case .violet: "Menekşe"
        case .mint: "Nane"
        case .rose: "Gül"
        case .amber: "Kehribar"
        }
    }
}

extension NotificationStyle {
    var name: LocalizedStringResource {
        switch self {
        case .banner: "Banner"
        case .popup: "Popup"
        case .overlay: "Tam ekran"
        }
    }

    var symbol: String {
        switch self {
        case .banner: "rectangle.topthird.inset.filled"
        case .popup: "rectangle.center.inset.filled"
        case .overlay: "rectangle.inset.filled"
        }
    }
}

extension ExerciseCategory {
    var name: LocalizedStringResource {
        switch self {
        case .eyes: "Göz"
        case .movement: "Hareket"
        case .general: "Genel"
        }
    }

    var symbol: String {
        switch self {
        case .eyes: "eye.fill"
        case .movement: "figure.walk"
        case .general: "sparkles"
        }
    }

    var theme: ColorTheme {
        switch self {
        case .eyes: .ocean
        case .movement: .sunset
        case .general: .violet
        }
    }
}

/// Uygulamanın kendi renkleri (mola türünden bağımsız).
enum Brand {
    static let colors = [Color(hex: 0x4B1FD6), Color(hex: 0x3A5BFF), Color(hex: 0xFF4FA8)]
    static let gradient = LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
}

// MARK: - Hareketi azalt

private struct ReduceAnimationsSettingKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Ayarlardaki "Animasyonları azalt".
    var reduceAnimationsSetting: Bool {
        get { self[ReduceAnimationsSettingKey.self] }
        set { self[ReduceAnimationsSettingKey.self] = newValue }
    }
}

private struct InWindowGlassKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Tanıtım görüntüsü alınıyor: paneller pencere arkasını göstermez (bkz. `PanelBlur`).
    var inWindowGlass: Bool {
        get { self[InWindowGlassKey.self] }
        set { self[InWindowGlassKey.self] = newValue }
    }
}

/// Sistemdeki "Hareketi azalt" veya uygulamadaki "Animasyonları azalt" açıksa true.
@propertyWrapper
struct ReducedMotion: DynamicProperty {
    @Environment(\.accessibilityReduceMotion) private var system
    @Environment(\.reduceAnimationsSetting) private var setting
    var wrappedValue: Bool { system || setting }
}

// MARK: - Süre biçimleri

enum TimeText {
    /// 75 → "1:15", 3725 → "1:02:05"
    static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.up)))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    /// Menü çubuğu için kısa metin: "18 dk", son dakikada "0:42".
    static func menuBar(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.up)))
        if total <= 60 { return clock(seconds) }
        let minutes = Int((Double(total) / 60).rounded(.up))
        return String(localized: "\(minutes) dk")
    }

    /// Ayarlar için: 20 → "20 sn", 300 → "5 dk", 90 → "1 dk 30 sn"
    static func duration(seconds: Int) -> String {
        let m = seconds / 60, s = seconds % 60
        if m == 0 { return String(localized: "\(s) sn") }
        if s == 0 { return String(localized: "\(m) dk") }
        return String(localized: "\(m) dk \(s) sn")
    }
}
