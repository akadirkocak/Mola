import Foundation
import Observation

/// Ayarları UserDefaults'ta JSON olarak tutar.
@Observable
final class SettingsStore {
    private static let key = "settings.v1"
    private let defaults: KeyValueStore

    var value: AppSettings {
        didSet {
            guard value != oldValue else { return }
            save()
            onChange?(oldValue, value)
        }
    }

    /// Ayar değişince çağrılır (dock ikonu gibi yan etkiler için).
    @ObservationIgnored var onChange: ((AppSettings, AppSettings) -> Void)?

    init(defaults: KeyValueStore = UserDefaults.standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data),
           !decoded.breakTypes.isEmpty {
            value = Defaults.relocalized(decoded)
            if value != decoded { save() }
        } else {
            value = Defaults.settings()
            save()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: Self.key)
        }
    }

    var enabledBreakTypes: [BreakType] { value.breakTypes.filter(\.isEnabled) }

    func exercises(in category: ExerciseCategory) -> [Exercise] {
        value.exercises.filter { $0.category == category }
    }
}
