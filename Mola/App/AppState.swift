import AppKit
import Observation
import SwiftUI

/// Uygulamanın tek merkezi: ayarlar, istatistik, zamanlayıcı ve pencereler.
@Observable
final class AppState {
    static let shared = AppState()

    let settings: SettingsStore
    let stats: StatsStore
    let scheduler: BreakScheduler
    @ObservationIgnored let monitor = SystemMonitor()
    @ObservationIgnored let presenter = BreakPresenter()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var activity: NSObjectProtocol?
    @ObservationIgnored private var started = false

    /// Ayarlar penceresinde açık olan sayfa.
    var settingsPage: SettingsPage = .general
    /// Ayarlar penceresini açar; menü çubuğu etiketi SwiftUI'nin `openWindow` eylemini buraya kaydeder.
    @ObservationIgnored var openSettingsWindow: (() -> Void)?

    func showSettings(_ page: SettingsPage? = nil) {
        if let page { settingsPage = page }
        openSettingsWindow?()
        NSApp.activate()
    }

    private init() {
        #if DEBUG
        if CommandLine.arguments.contains("--snapshot") || CommandLine.arguments.contains("--sandbox") {
            // Görünüm dökümü ve testler gerçek ayarlara ve istatistiğe dokunmaz.
            let suite = "app.mola.snapshot"
            let defaults = UserDefaults(suiteName: suite)!
            defaults.removePersistentDomain(forName: suite)
            settings = SettingsStore(defaults: defaults)
            stats = StatsStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("mola-snapshot-\(UUID().uuidString).json"))
            scheduler = BreakScheduler(settings: settings, stats: stats, defaults: defaults)
            return
        }
        #endif
        settings = SettingsStore()
        stats = StatsStore()
        scheduler = BreakScheduler(settings: settings, stats: stats)
    }

    func start() {
        guard !started else { return }
        started = true

        scheduler.presenter = presenter
        scheduler.idleProvider = { [monitor] in monitor.idleSeconds }
        scheduler.isAwayProvider = { [monitor] in monitor.isAway }
        scheduler.playSound = { SoundPlayer.play($0) }
        presenter.onSafetyTimeout = { [scheduler] in scheduler.end(.cancelled) }

        monitor.onAwayBegan = { [scheduler] in scheduler.awayBegan() }
        monitor.onAwayEnded = { [scheduler] duration in scheduler.awayEnded(duration: duration) }
        monitor.start()

        settings.onChange = { [weak self] old, new in
            if old.showDockIcon != new.showDockIcon { self?.applyDockIcon() }
        }
        applyDockIcon()

        // App Nap sayacı yavaşlatmasın; sistemin uyumasına engel olmaz.
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep],
            reason: "Mola sayaçları"
        )

        let timer = Timer(timeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated { AppState.shared.scheduler.tick() }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    #if DEBUG
    /// Test: zamanlayıcı takılmış gibi davranır (emniyet kapanışını ölçmek için).
    func debugStopTimer() {
        timer?.invalidate()
        timer = nil
    }
    #endif

    func applyDockIcon() {
        NSApp.setActivationPolicy(settings.value.showDockIcon ? .regular : .accessory)
    }

    func quit() {
        NSApp.terminate(nil)
    }

    /// Uygulamayı kapatıp yeniden açar (dil değişikliği için).
    func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }
}

/// Pencerelerin kök görünümü: AppState'i ve "Animasyonları azalt" ayarını ortama koyar.
struct AppRoot<Content: View>: View {
    private let app = AppState.shared
    @ViewBuilder var content: Content

    var body: some View {
        content
            .environment(app)
            .environment(\.reduceAnimationsSetting, app.settings.value.reduceAnimations)
    }
}
