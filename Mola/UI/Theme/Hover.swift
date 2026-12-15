import AppKit
import SwiftUI

/// Fare üzerine gelince haber verir. SwiftUI'nin `onHover`'ından farkı: pencere odakta
/// olmasa da çalışır (mola pencereleri odağı almadan açılır).
private struct HoverTracker: NSViewRepresentable {
    var onChange: (Bool) -> Void

    func makeNSView(context: Context) -> HoverTrackingView {
        let view = HoverTrackingView()
        view.onChange = onChange
        return view
    }

    func updateNSView(_ view: HoverTrackingView, context: Context) {
        view.onChange = onChange
    }
}

private final class HoverTrackingView: NSView {
    var onChange: ((Bool) -> Void)?
    private var area: NSTrackingArea?
    private var observer: NSObjectProtocol?
    private var inside = false

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        let new = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(new)
        area = new
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        guard let window else { return }
        // Pencere gizlenirken "çıktı" olayı gelmez; vurgu takılı kalmasın.
        observer = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let window = self.window else { return }
                if !window.occlusionState.contains(.visible) { self.set(false) }
            }
        }
    }

    override func mouseEntered(with event: NSEvent) { set(true) }
    override func mouseExited(with event: NSEvent) { set(false) }

    /// Yalnızca izler; tıklamalar alttaki butona gider.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private func set(_ value: Bool) {
        guard value != inside else { return }
        inside = value
        onChange?(value)
    }
}

extension View {
    /// Fare üzerine gelince / ayrılınca çağrılır; odakta olmayan pencerede de çalışır.
    func onHoverAlways(_ action: @escaping (Bool) -> Void) -> some View {
        background(HoverTracker(onChange: action))
    }

    /// Üzerine gelince hafif vurgu (ve istenirse büyüme). Düz butonlar için.
    func hoverHighlight<S: Shape>(_ shape: S, scale: CGFloat = 1, strength: Double = 0.09) -> some View {
        modifier(HoverHighlight(shape: shape, scale: scale, strength: strength))
    }
}

private struct HoverHighlight<S: Shape>: ViewModifier {
    var shape: S
    var scale: CGFloat
    var strength: Double

    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func body(content: Content) -> some View {
        let active = hovering && isEnabled
        content
            .overlay(shape.fill(Color.primary.opacity(active ? strength : 0)).allowsHitTesting(false))
            .scaleEffect(active ? scale : 1)
            .animation(.easeOut(duration: 0.14), value: active)
            .onHoverAlways { hovering = $0 }
    }
}
