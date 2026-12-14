import SwiftUI

/// Mola bitince gösterilen küçük kutlama: onay işareti, yayılan halka ve konfeti.
struct CelebrationView: View {
    var theme: ColorTheme
    var size: CGFloat = 220

    @ReducedMotion private var reducedMotion
    @State private var start = Date()
    @State private var particles = Particle.burst(count: 64)
    @State private var popped = false

    var body: some View {
        ZStack {
            if !reducedMotion {
                Circle()
                    .stroke(theme.gradient, lineWidth: 3)
                    .scaleEffect(popped ? 1.0 : 0.3)
                    .opacity(popped ? 0 : 0.9)
                    .animation(.easeOut(duration: 1.4), value: popped)

                TimelineView(.animation) { timeline in
                    Canvas { context, canvasSize in
                        draw(in: &context, size: canvasSize, time: timeline.date.timeIntervalSince(start))
                    }
                }
                .frame(width: size * 1.7, height: size * 1.7)
                .allowsHitTesting(false)
            }

            GlossyIcon(symbol: "checkmark", theme: theme, size: size * 0.5, circular: true)
                .scaleEffect(popped || reducedMotion ? 1 : 0.4)
                .animation(.spring(duration: 0.6, bounce: 0.45), value: popped)
        }
        .frame(width: size, height: size)
        .onAppear {
            start = Date()
            popped = true
        }
    }

    private func draw(in context: inout GraphicsContext, size canvas: CGSize, time: TimeInterval) {
        let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
        let palette = theme.colors + [.white, Color(hex: 0xFFE27A)]
        for particle in particles {
            let t = time - particle.delay
            guard t > 0, t < particle.life else { continue }
            let p = t / particle.life
            let eased = 1 - pow(1 - p, 3)
            let distance = particle.speed * size * 0.75 * eased
            let x = center.x + cos(particle.angle) * distance
            let y = center.y + sin(particle.angle) * distance + 60 * p * p
            var piece = context
            piece.opacity = 1 - p * p
            piece.translateBy(x: x, y: y)
            piece.rotate(by: .radians(particle.spin * t))
            let rect = CGRect(x: -particle.size / 2, y: -particle.size / 4, width: particle.size, height: particle.size / 2)
            let path = particle.round ? Path(ellipseIn: rect.insetBy(dx: 0, dy: -particle.size / 4)) : Path(roundedRect: rect, cornerRadius: 1.5)
            piece.fill(path, with: .color(palette[particle.color % palette.count]))
        }
    }
}

nonisolated struct Particle: Sendable {
    var angle: Double
    var speed: Double
    var spin: Double
    var size: Double
    var life: Double
    var delay: Double
    var color: Int
    var round: Bool

    static func burst(count: Int) -> [Particle] {
        (0..<count).map { index in
            Particle(
                angle: .random(in: 0..<(2 * .pi)),
                speed: .random(in: 0.55...1.1),
                spin: .random(in: -6...6),
                size: .random(in: 5...10),
                life: .random(in: 1.3...2.4),
                delay: .random(in: 0...0.18),
                color: index,
                round: index % 4 == 0
            )
        }
    }
}
