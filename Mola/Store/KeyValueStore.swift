import Foundation

/// Küçük anahtar-değer deposu. Uygulama UserDefaults kullanır; testler `MemoryStore` ile
/// bellekte çalışır ve diskte hiçbir dosya bırakmaz.
nonisolated protocol KeyValueStore: AnyObject {
    func data(forKey key: String) -> Data?
    func double(forKey key: String) -> Double
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
}

extension UserDefaults: KeyValueStore {}

/// Yalnızca bellekte duran depo (testler ve görünüm dökümü için).
nonisolated final class MemoryStore: KeyValueStore {
    private var values: [String: Any] = [:]

    func data(forKey key: String) -> Data? { values[key] as? Data }
    func double(forKey key: String) -> Double { values[key] as? Double ?? 0 }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
    func removeObject(forKey key: String) { values[key] = nil }
}
