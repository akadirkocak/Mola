import Foundation

/// Uygulama hakkında sabit bilgiler.
enum AppInfo {
    static let developer = "Abdulkadir Kocak"
    static let githubURL = URL(string: "https://github.com/akadirkocak")!
    static let githubLabel = "github.com/akadirkocak"

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    }

    /// Derleme numarası: derleme anındaki commit sayısı (Scripts/build.sh verir).
    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "–"
    }
}
