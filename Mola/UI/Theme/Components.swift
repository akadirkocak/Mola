import SwiftUI

/// Parlak, hafif 3D görünümlü gradyan ikon.
struct GlossyIcon: View {
    var symbol: String
    var colors: [Color]
    var size: CGFloat = 44
    var circular = false

    init(symbol: String, theme: ColorTheme, size: CGFloat = 44, circular: Bool = false) {
        self.symbol = symbol
        colors = theme.colors
        self.size = size
        self.circular = circular
    }

    init(symbol: String, colors: [Color], size: CGFloat = 44, circular: Bool = false) {
        self.symbol = symbol
        self.colors = colors
        self.size = size
        self.circular = circular
    }

    private var shape: AnyShape {
        circular ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }

    var body: some View {
        ZStack {
            shape.fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            // Üstten vuran ışık
            shape.fill(
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.55), location: 0),
                        .init(color: .white.opacity(0.08), location: 0.5),
                        .init(color: .clear, location: 0.51),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .blendMode(.softLight)
            // Alt kenarda derinlik
            shape.fill(LinearGradient(colors: [.clear, .black.opacity(0.22)], startPoint: .center, endPoint: .bottom))
            shape.stroke(
                LinearGradient(colors: [.white.opacity(0.7), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom),
                lineWidth: max(0.75, size * 0.025)
            )
            .padding(max(0.75, size * 0.025) / 2)
            Image(systemName: symbol)
                .font(.system(size: size * 0.46, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.28), radius: size * 0.04, y: size * 0.03)
        }
        .frame(width: size, height: size)
        .shadow(color: colors[min(1, colors.count - 1)].opacity(0.45), radius: size * 0.18, y: size * 0.1)
    }
}

/// Geri sayım halkası. `breathing` açıkken yavaşça büyüyüp küçülür.
struct CountdownRing<Center: View>: View {
    var progress: Double
    var theme: ColorTheme
    var lineWidth: CGFloat = 14
    var breathing = false
    @ViewBuilder var center: () -> Center

    @ReducedMotion private var reducedMotion
    @State private var inhale = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(.primary.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, progress))
                .stroke(theme.angular, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: theme.glow.opacity(0.7), radius: lineWidth * 0.9)
                .animation(reducedMotion ? nil : .linear(duration: 1), value: progress)
            center()
        }
        .padding(lineWidth / 2)
        .scaleEffect(breathing && !reducedMotion ? (inhale ? 1.045 : 0.975) : 1)
        .onAppear {
            guard breathing, !reducedMotion else { return }
            withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) { inhale = true }
        }
    }
}

/// Büyük, yuvarlak ana buton.
struct BigRoundButton: View {
    var symbol: String
    var colors: [Color]
    var size: CGFloat = 96
    /// Nabız halkası yalnızca buton gerçekten ekrandayken döner; gizli pencerede işlemci harcamaz.
    var pulsing = true
    var action: () -> Void

    @ReducedMotion private var reducedMotion
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                if pulsing, !reducedMotion {
                    PulseRing(color: colors[min(1, colors.count - 1)])
                } else {
                    Circle().fill(colors[min(1, colors.count - 1)].opacity(0.22))
                }
                GlossyIcon(symbol: symbol, colors: colors, size: size, circular: true)
                    .scaleEffect(hovering ? 1.05 : 1)
            }
            .frame(width: size * 1.35, height: size * 1.35)
            .contentShape(Circle())
        }
        .buttonStyle(PressScaleStyle())
        .onHoverAlways { inside in
            withAnimation(reducedMotion ? nil : .spring(duration: 0.3)) { hovering = inside }
        }
    }
}

/// Dışa doğru büyüyüp sönen halka. Görünümden kaldırılınca animasyon da biter.
private struct PulseRing: View {
    var color: Color
    @State private var pulse = false

    var body: some View {
        Circle()
            .fill(color.opacity(pulse ? 0.0 : 0.35))
            .scaleEffect(pulse ? 1.35 : 1.0)
            .onAppear {
                withAnimation(.easeOut(duration: 2.4).repeatForever(autoreverses: false)) { pulse = true }
            }
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

/// Cam efektli panel. Cam, içeriğin arkasında ayrı bir katmandır; altında sade bir
/// dolgu durur, böylece içerik camın çizilmesine bağlı kalmaz.
struct GlassCard: ViewModifier {
    var cornerRadius: CGFloat = 20
    var tint: Color?

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.primary.opacity(0.045))
                    if let tint { shape.fill(tint) }
                    Color.clear.glassEffect(.regular.tint(tint), in: shape)
                }
            }
            .overlay(shape.strokeBorder(.primary.opacity(0.08), lineWidth: 0.75))
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 20, tint: Color? = nil) -> some View {
        modifier(GlassCard(cornerRadius: cornerRadius, tint: tint))
    }
}

/// Pencerenin arkasını bulanıklaştıran sistem camı; köşeleri yuvarlatılabilir.
struct BehindWindowBlur: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var cornerRadius: CGFloat = 0

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.state = .active
        view.isEmphasized = true
        apply(to: view)
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        apply(to: view)
    }

    private func apply(to view: NSVisualEffectView) {
        view.material = material
        view.maskImage = cornerRadius > 0 ? Self.mask(cornerRadius: cornerRadius) : nil
    }

    /// Köşeleri yuvarlak, ortası esneyen maske.
    private static func mask(cornerRadius r: CGFloat) -> NSImage {
        let edge = r * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: r, left: r, bottom: r, right: r)
        image.resizingMode = .stretch
        return image
    }
}

/// Panelin arkasındaki bulanıklık. Normalde pencerenin arkasını (masaüstünü) bulanıklaştırır.
/// Tanıtım görüntüleri alınırken (`inWindowGlass`) masaüstü görüntüye girmesin diye
/// yerine yarı saydam düz bir dolgu çizilir.
struct PanelBlur: View {
    var material: NSVisualEffectView.Material = .hudWindow
    var cornerRadius: CGFloat = 0
    @Environment(\.inWindowGlass) private var inWindowGlass

    var body: some View {
        if inWindowGlass {
            if material == .fullScreenUI {
                Color.clear
            } else {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color(hex: 0x17142E).opacity(0.74))
            }
        } else {
            BehindWindowBlur(material: material, cornerRadius: cornerRadius)
        }
    }
}

/// Küçük renkli durum etiketi.
struct StatusChip: View {
    var text: LocalizedStringResource
    var symbol: String
    var color: Color

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
                .shadow(color: color.opacity(0.9), radius: 3)
            Image(systemName: symbol).font(.system(size: 9, weight: .bold))
            Text(text).font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(.white.opacity(0.2), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
    }
}

/// Yumuşak kapsül buton. `colors` verilirse gradyan dolgulu (öne çıkan) olur.
/// Mola pencerelerinde sistem butonları odak dışında soluk göründüğü için kendi çizimimiz.
struct SoftButtonStyle: ButtonStyle {
    var colors: [Color]?
    var onDark = true
    var compact = false
    var circular = false
    /// En küçük boy (erteleme butonları).
    var small = false

    func makeBody(configuration: Configuration) -> some View {
        SoftButtonBody(configuration: configuration, style: self)
    }
}

/// Butonun çizimi; fare üzerindeyken parlaklaşır.
private struct SoftButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let style: SoftButtonStyle

    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    var body: some View {
        let filled = style.colors != nil
        let onDark = style.onDark
        let compact = style.compact
        let small = style.small
        let circular = style.circular
        let hover = hovering && isEnabled
        let shape = Capsule()
        configuration.label
            .font(.system(size: small ? 11.5 : (compact ? 12.5 : 14.5), weight: .semibold))
            .foregroundStyle(filled || onDark ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, circular ? (compact ? 8 : 11) : (small ? 9 : (compact ? 10 : 16)))
            .padding(.vertical, small ? 4 : (compact ? (circular ? 8 : 6) : 10))
            .background {
                if let colors = style.colors {
                    shape.fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    shape.fill(LinearGradient(colors: [.white.opacity(0.4), .clear], startPoint: .top, endPoint: .center))
                        .blendMode(.softLight)
                    shape.fill(.white.opacity(hover ? 0.16 : 0))
                } else {
                    shape.fill(onDark ? Color.white.opacity(hover ? 0.28 : 0.15) : Color.primary.opacity(hover ? 0.15 : 0.07))
                }
            }
            .overlay(
                shape.strokeBorder(
                    filled || onDark ? Color.white.opacity(hover ? 0.55 : 0.3) : Color.primary.opacity(hover ? 0.18 : 0.08),
                    lineWidth: 0.75
                )
            )
            .shadow(
                color: (style.colors?[min(1, (style.colors?.count ?? 1) - 1)] ?? .clear).opacity(hover ? 0.55 : 0.35),
                radius: hover ? 9 : 6, y: 2
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : (hover && filled ? 1.02 : 1))
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.14), value: hover)
            .contentShape(shape)
            .focusEffectDisabled()
            .onHoverAlways { hovering = $0 }
    }
}

/// İki renkli yumuşak ışık lekesi (bulanıklık filtresi kullanmadan).
struct GlowSpot: View {
    var color: Color
    var diameter: CGFloat

    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [color, color.opacity(0)], center: .center, startRadius: 0, endRadius: diameter / 2))
            .frame(width: diameter, height: diameter)
    }
}
