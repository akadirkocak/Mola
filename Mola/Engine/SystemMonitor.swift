import AppKit
import CoreGraphics

/// Ekran kilidi, uyku ve boşta kalma süresini izler.
final class SystemMonitor {
    private var isLocked = false
    private var isAsleep = false
    private var isScreenAsleep = false
    private var isSessionInactive = false
    private var awayStart: Date?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    /// Kullanıcı bilgisayardan ayrıldı (kilit / uyku).
    var onAwayBegan: (() -> Void)?
    /// Kullanıcı geri döndü; parametre uzakta geçen süre (saniye).
    var onAwayEnded: ((TimeInterval) -> Void)?

    var isAway: Bool { isLocked || isAsleep || isScreenAsleep || isSessionInactive }

    /// Son fare/klavye hareketinden bu yana geçen saniye. İzin gerektirmez.
    var idleSeconds: TimeInterval {
        guard let anyInput = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    func start() {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()

        observe(workspace, NSWorkspace.willSleepNotification) { $0.isAsleep = true }
        observe(workspace, NSWorkspace.didWakeNotification) { $0.isAsleep = false }
        observe(workspace, NSWorkspace.screensDidSleepNotification) { $0.isScreenAsleep = true }
        observe(workspace, NSWorkspace.screensDidWakeNotification) { $0.isScreenAsleep = false }
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification) { $0.isSessionInactive = true }
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { $0.isSessionInactive = false }
        observe(distributed, Notification.Name("com.apple.screenIsLocked")) { $0.isLocked = true }
        observe(distributed, Notification.Name("com.apple.screenIsUnlocked")) { $0.isLocked = false }
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, _ change: @escaping @MainActor (SystemMonitor) -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let wasAway = self.isAway
                change(self)
                #if DEBUG
                print("  sistem olayı: \(name.rawValue) → kilit=\(self.isLocked) uyku=\(self.isAsleep) ekranUyku=\(self.isScreenAsleep) oturumPasif=\(self.isSessionInactive)")
                #endif
                self.awayChanged(from: wasAway)
            }
        }
        observers.append((center, token))
    }

    private func awayChanged(from wasAway: Bool) {
        let nowAway = isAway
        if !wasAway, nowAway {
            awayStart = Date()
            onAwayBegan?()
        } else if wasAway, !nowAway {
            let duration = awayStart.map { Date().timeIntervalSince($0) } ?? 0
            awayStart = nil
            onAwayEnded?(max(0, duration))
        }
    }
}
