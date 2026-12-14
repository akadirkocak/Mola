import Foundation

/// İlk açılışta oluşturulan varsayılanlar. Metinler o anki dilde kaydedilir ve
/// ayarlardan değiştirilebilir; dil değişince dokunulmamış varsayılan metinler yeni dile çevrilir.
nonisolated enum Defaults {
    private struct ExerciseSpec {
        var category: ExerciseCategory
        var text: LocalizedStringResource
        var symbol: String
    }

    private static let eyeTitle: LocalizedStringResource = "Göz molası"
    private static let eyeMessage: LocalizedStringResource = "20-20-20 kuralı: 20 saniye boyunca 6 metre uzağa bak."
    private static let moveTitle: LocalizedStringResource = "Hareket molası"
    private static let moveMessage: LocalizedStringResource = "Ayağa kalk, biraz yürü ve esne."

    private static let exerciseSpecs: [ExerciseSpec] = [
        ExerciseSpec(category: .eyes, text: "En az 6 metre uzaktaki bir noktaya bak.", symbol: "binoculars.fill"),
        ExerciseSpec(category: .eyes, text: "Yavaşça 10 kez göz kırp.", symbol: "eye.fill"),
        ExerciseSpec(category: .eyes, text: "Gözlerini kapat ve dinlendir.", symbol: "moon.zzz.fill"),
        ExerciseSpec(category: .eyes, text: "Gözlerini yavaşça yukarı, aşağı, sağa ve sola hareket ettir.", symbol: "arrow.up.and.down.and.arrow.left.and.right"),

        ExerciseSpec(category: .movement, text: "Ayağa kalk ve birkaç dakika yürü.", symbol: "figure.walk"),
        ExerciseSpec(category: .movement, text: "Parmak ucunda 15 kez yüksel (baldır).", symbol: "figure.strengthtraining.functional"),
        ExerciseSpec(category: .movement, text: "Ayak bileklerini iki yöne çevir.", symbol: "arrow.triangle.2.circlepath"),
        ExerciseSpec(category: .movement, text: "Omuzlarını ve boynunu esnet.", symbol: "figure.cooldown"),
        ExerciseSpec(category: .movement, text: "Sırtını esnet: kollarını yukarı uzat.", symbol: "figure.flexibility"),
        ExerciseSpec(category: .movement, text: "Bir bardak su iç.", symbol: "waterbottle.fill"),

        ExerciseSpec(category: .general, text: "Derin bir nefes al, yavaşça ver.", symbol: "wind"),
        ExerciseSpec(category: .general, text: "Bir bardak su iç.", symbol: "drop.fill"),
    ]

    static func breakTypes() -> [BreakType] {
        [
            BreakType(
                title: String(localized: eyeTitle),
                message: String(localized: eyeMessage),
                intervalMinutes: 20,
                durationSeconds: 20,
                style: .popup,
                soundName: "Glass",
                theme: .ocean,
                symbol: "eye.fill",
                category: .eyes,
                isBuiltIn: true
            ),
            BreakType(
                title: String(localized: moveTitle),
                message: String(localized: moveMessage),
                intervalMinutes: 50,
                durationSeconds: 300,
                style: .overlay,
                soundName: "Hero",
                theme: .sunset,
                symbol: "figure.walk",
                category: .movement,
                isBuiltIn: true
            ),
        ]
    }

    static func exercises() -> [Exercise] {
        exerciseSpecs.map { Exercise(category: $0.category, text: String(localized: $0.text), symbol: $0.symbol) }
    }

    static func settings() -> AppSettings {
        var s = AppSettings()
        s.breakTypes = breakTypes()
        s.exercises = exercises()
        return s
    }

    // MARK: - Dil değişimi

    static let languages = ["tr", "de", "en"]

    private static func text(_ resource: LocalizedStringResource, language: String) -> String {
        var copy = resource
        copy.locale = Locale(identifier: language)
        return String(localized: copy)
    }

    /// Herhangi bir dildeki varsayılan metin → şu anki dildeki karşılığı.
    private static func translationMap() -> [String: String] {
        var map: [String: String] = [:]
        let all = [eyeTitle, eyeMessage, moveTitle, moveMessage] + exerciseSpecs.map(\.text)
        for resource in all {
            let current = String(localized: resource)
            for language in languages {
                map[text(resource, language: language)] = current
            }
        }
        return map
    }

    /// Kullanıcının değiştirmediği varsayılan metinleri şu anki dile çevirir.
    /// Elle yazılmış metinler hiçbir varsayılanla eşleşmediği için aynen kalır.
    static func relocalized(_ settings: AppSettings) -> AppSettings {
        let map = translationMap()
        var s = settings
        for i in s.breakTypes.indices where s.breakTypes[i].isBuiltIn {
            if let title = map[s.breakTypes[i].title] { s.breakTypes[i].title = title }
            if let message = map[s.breakTypes[i].message] { s.breakTypes[i].message = message }
        }
        for i in s.exercises.indices {
            if let text = map[s.exercises[i].text] { s.exercises[i].text = text }
        }
        return s
    }

    // MARK: - Seçenek listeleri

    /// macOS ile gelen sistem sesleri.
    static let soundNames = [
        "Glass", "Hero", "Ping", "Pop", "Purr", "Tink", "Blow", "Bottle",
        "Frog", "Funk", "Morse", "Submarine", "Sosumi", "Basso",
    ]

    /// Egzersiz önerileri için seçilebilen ikonlar.
    static let exerciseSymbols = [
        "eye.fill", "binoculars.fill", "moon.zzz.fill", "arrow.up.and.down.and.arrow.left.and.right",
        "figure.walk", "figure.cooldown", "figure.flexibility", "figure.strengthtraining.functional",
        "figure.mind.and.body", "arrow.triangle.2.circlepath", "hand.raised.fill",
        "waterbottle.fill", "drop.fill", "wind", "leaf.fill", "heart.fill", "sparkles", "sun.max.fill",
    ]

    static let symbolChoices = [
        "eye.fill", "figure.walk", "drop.fill", "waterbottle.fill", "cup.and.saucer.fill",
        "wind", "leaf.fill", "heart.fill", "sparkles", "sun.max.fill", "moon.stars.fill",
        "figure.cooldown", "figure.flexibility", "figure.mind.and.body", "hand.raised.fill",
        "bolt.fill", "flame.fill", "pills.fill", "fork.knife", "phone.fill",
    ]
}
