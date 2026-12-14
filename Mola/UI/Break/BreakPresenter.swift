import AppKit
import SwiftUI

/// Tıklanınca odak alabilen kenarlıksız panel.
private final class BreakPanel: NSPanel {
    var allowsKey = false
    override var canBecomeKey: Bool { allowsKey }
    override var canBecomeMain: Bool { false }
}

/// Pencere odakta değilken de ilk tıklamayı butona ileten görünüm.
private final class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Mola pencerelerini (banner, popup, tam ekran) ve "Mola yaklaşıyor" uyarısını yönetir.
final class BreakPresenter: BreakPresenting {
    private var breakWindows: [NSWindow] = []
    private var warningPanel: NSPanel?
    private var safetyTimer: Timer?
    private var previousApp: NSRunningApplication?
    private var presentationID = 0

    /// Pencere, mola süresinden belirgin şekilde uzun açık kalırsa çağrılır.
    var onSafetyTimeout: (() -> Void)?

    /// Tam ekran pencerenin seviyesi: menü çubuğu ve Dock'un üstünde, sistem pencerelerinin altında.
    static let overlayLevel = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 2)
    /// Süre dolduktan sonra pencerenin en fazla açık kalacağı ek süre.
    static let safetyMargin: TimeInterval = 12

    // MARK: - Mola

    func present(_ session: BreakSession) {
        closeBreakWindows(animated: false)
        presentationID += 1
        let id = presentationID

        switch session.type.style {
        case .banner:
            breakWindows = [makeBanner(session)]
        case .popup:
            breakWindows = [makePopup(session)]
        case .overlay:
            previousApp = NSWorkspace.shared.frontmostApplication
            breakWindows = NSScreen.screens.map { makeOverlay(session, screen: $0) }
        }

        for window in breakWindows {
            window.alphaValue = 0
            window.orderFrontRegardless()
        }
        if session.type.style == .overlay {
            NSApp.activate()
            breakWindows.first?.makeKey()
        }
        WindowFade.run(breakWindows, to: 1, duration: 0.3)

        armSafety(total: session.total, id: id)
    }

    func dismissBreak() {
        closeBreakWindows(animated: true)
    }

    private func closeBreakWindows(animated: Bool) {
        safetyTimer?.invalidate()
        safetyTimer = nil
        presentationID += 1
        let windows = breakWindows
        breakWindows = []
        guard !windows.isEmpty else { return }

        if let previousApp, previousApp != NSRunningApplication.current {
            previousApp.activate()
        }
        previousApp = nil

        guard animated else {
            windows.forEach { $0.orderOut(nil) }
            return
        }
        WindowFade.run(windows, to: 0, duration: 0.25) {
            windows.forEach { $0.orderOut(nil) }
        }
    }

    /// İki katmanlı güvenlik: zamanlayıcı takılırsa pencere kendini kapatır;
    /// ana iş parçacığı da takılırsa uygulama kapanır. Ekran hiçbir durumda kilitli kalmaz.
    private func armSafety(total: TimeInterval, id: Int) {
        let limit = total + BreakScheduler.finishDisplaySeconds + Self.safetyMargin

        let timer = Timer(timeInterval: limit, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.presentationID == id else { return }
                self.closeBreakWindows(animated: false)
                self.onSafetyTimeout?()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        safetyTimer = timer

        Watchdog.arm(id: id, after: limit + 20)
    }

    // MARK: - Pencereler

    private func makePanel(size: NSSize, level: NSWindow.Level, allowsKey: Bool = true) -> BreakPanel {
        let panel = BreakPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.allowsKey = allowsKey
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isFloatingPanel = true
        panel.level = level   // isFloatingPanel seviyeyi sıfırladığı için sonra atanır
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        // Mola pencereleri her zaman koyu camdır; renkler açık modda da aynı görünür.
        panel.appearance = NSAppearance(named: .darkAqua)
        return panel
    }

    private func host<V: View>(_ view: V, in panel: NSPanel) {
        let hosting = ClickThroughHostingView(rootView: AppRoot { view.environment(\.colorScheme, .dark) })
        hosting.frame = NSRect(origin: .zero, size: panel.frame.size)
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting
    }

    private var targetScreen: NSScreen? { NSScreen.main ?? NSScreen.screens.first }

    private func makePopup(_ session: BreakSession) -> NSWindow {
        // Kartın çevresinde gölgeye yetecek kadar boş pay bırakılır.
        let size = NSSize(width: BreakCardView.Metrics.popup.width + 80, height: 520)
        let panel = makePanel(size: size, level: .floating)
        host(PopupBreakView(session: session), in: panel)
        if let frame = targetScreen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2))
        }
        return panel
    }

    private func makeBanner(_ session: BreakSession) -> NSWindow {
        let size = NSSize(width: BannerBreakView.width + 60, height: 160)
        let panel = makePanel(size: size, level: .statusBar)
        host(BannerBreakView(session: session), in: panel)
        if let frame = targetScreen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: frame.maxX - size.width + 14, y: frame.maxY - size.height))
        }
        return panel
    }

    private func makeOverlay(_ session: BreakSession, screen: NSScreen) -> NSWindow {
        let panel = makePanel(size: screen.frame.size, level: Self.overlayLevel, allowsKey: true)
        host(OverlayBreakView(session: session), in: panel)
        panel.setFrame(screen.frame, display: true)
        return panel
    }

    // MARK: - Mola yaklaşıyor

    func showPreWarning(_ warning: PreWarning) {
        guard warningPanel == nil else { return }   // içerik zamanlayıcıdan canlı güncellenir
        let size = NSSize(width: PreWarningView.width + 60, height: 112)
        let panel = makePanel(size: size, level: .statusBar)
        host(PreWarningView(), in: panel)
        if let frame = targetScreen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.maxY - size.height))
        }
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        WindowFade.run([panel], to: 1, duration: 0.25)
        warningPanel = panel
    }

    func hidePreWarning() {
        guard let panel = warningPanel else { return }
        warningPanel = nil
        WindowFade.run([panel], to: 0, duration: 0.2) {
            panel.orderOut(nil)
        }
    }
}

/// Pencere saydamlığını kendi zamanlayıcısıyla değiştirir. (AppKit'in `animator()` geçişi
/// bu kenarlıksız panellerde çalışmadı: pencere saydam kalıyordu; ölçülerek görüldü.)
final class WindowFade: NSObject {
    private let windows: [NSWindow]
    private let start: [CGFloat]
    private let target: CGFloat
    private let duration: TimeInterval
    private let completion: (() -> Void)?
    private let began = Date()

    static func run(_ windows: [NSWindow], to target: CGFloat, duration: TimeInterval, completion: (() -> Void)? = nil) {
        guard !windows.isEmpty else { completion?(); return }
        let fade = WindowFade(windows: windows, target: target, duration: duration, completion: completion)
        // Zamanlayıcı hedefini (fade) bitene kadar canlı tutar.
        let timer = Timer(timeInterval: 1.0 / 60, target: fade, selector: #selector(step(_:)), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
    }

    private init(windows: [NSWindow], target: CGFloat, duration: TimeInterval, completion: (() -> Void)?) {
        self.windows = windows
        start = windows.map(\.alphaValue)
        self.target = target
        self.duration = max(0.01, duration)
        self.completion = completion
    }

    @objc private func step(_ timer: Timer) {
        let t = min(1, Date().timeIntervalSince(began) / duration)
        let eased = t * t * (3 - 2 * t)
        for (window, from) in zip(windows, start) {
            window.alphaValue = from + (target - from) * eased
        }
        if t >= 1 {
            timer.invalidate()
            completion?()
        }
    }
}

/// Ana iş parçacığı takılsa bile çalışan son emniyet: tam ekran mola penceresi
/// süresini çok aşarsa uygulamayı kapatır.
nonisolated enum Watchdog {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var armedID = 0
    nonisolated(unsafe) private static var aliveID = 0

    static func arm(id: Int, after seconds: TimeInterval) {
        lock.withLock { armedID = id; aliveID = id }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + seconds) {
            let stillArmed = lock.withLock { armedID == id && aliveID == id }
            guard stillArmed else { return }
            // Ana iş parçacığı cevap veriyorsa pencereyi o kapatmıştır; vermiyorsa çık.
            let answered = DispatchSemaphore(value: 0)
            DispatchQueue.main.async { answered.signal() }
            if answered.wait(timeout: .now() + 5) == .timedOut { exit(1) }
        }
    }
}
