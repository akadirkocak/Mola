#if DEBUG
import AppKit
import SwiftUI

/// Tanıtım sayfası (README) için görüntüleri üretir:
///   Mola --sandbox --showcase <klasör> -AppleLanguages "(en)"
/// Sahneler gerçek pencerelerde çizilir ve pencere kimliğiyle çekilir; pencereler opak olduğu
/// için masaüstünden hiçbir şey görüntüye girmez. Gerçek ayarlara ve istatistiğe dokunmaz.
enum Showcase {
    static func runIfRequested() {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--showcase"), args.count > index + 1 else { return }
        let directory = URL(fileURLWithPath: args[index + 1])
        Task { @MainActor in
            await run(directory: directory)
            exit(0)
        }
    }

    private static func run(directory: URL) async {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let app = AppState.shared
        app.settings.value.idleDetectionEnabled = false
        app.debugStopTimer()   // sayaçlar görüntüde sabit dursun
        Snapshot.fillSampleStats(app.stats)

        // Göz molasına 12:40, hareket molasına 42:40 kalsın.
        var now = Date()
        app.scheduler.tick(now: now)
        for _ in 0..<440 {
            now.addTimeInterval(1)
            app.scheduler.tick(now: now)
        }

        await capture(HeroScene(), size: CGSize(width: 1440, height: 900), to: directory.appendingPathComponent("hero.png"))
        await capture(RemindersScene(), size: CGSize(width: 1440, height: 680), to: directory.appendingPathComponent("reminders.png"))

        for page in [SettingsPage.breaks, .statistics] {
            app.showSettings(page)
            try? await Task.sleep(for: .milliseconds(1800))
            if let window = NSApp.windows.first(where: { $0.isVisible && $0.className.contains("AppKitWindow") }) {
                shoot(window, shadow: true, to: directory.appendingPathComponent("settings-\(page.rawValue).png"))
            } else {
                print("ayarlar penceresi bulunamadı: \(page.rawValue)")
            }
        }
    }

    private static func capture<V: View>(_ view: V, size: CGSize, to url: URL) async {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isOpaque = true
        window.backgroundColor = .black
        window.hasShadow = false
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = NSHostingView(rootView: AppRoot {
            view
                .environment(\.colorScheme, .dark)
                .environment(\.inWindowGlass, true)
        })
        if let frame = NSScreen.main?.visibleFrame {
            window.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2))
        }
        window.orderFrontRegardless()
        try? await Task.sleep(for: .milliseconds(2000))
        shoot(window, shadow: false, to: url)
        window.orderOut(nil)
    }

    private static func shoot(_ window: NSWindow, shadow: Bool, to url: URL) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-x"] + (shadow ? [] : ["-o"]) + ["-l", "\(window.windowNumber)", url.path]
        do {
            try process.run()
            process.waitUntilExit()
            print("çekildi: \(url.lastPathComponent) (\(Int(window.frame.width))x\(Int(window.frame.height)), çıkış \(process.terminationStatus))")
        } catch {
            print("çekilemedi: \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    static func session(_ category: ExerciseCategory, remaining fraction: Double, exerciseIndex: Int = 0) -> BreakSession? {
        let app = AppState.shared
        guard let type = app.settings.value.breakTypes.first(where: { $0.category == category }) else { return nil }
        let pool = app.settings.exercises(in: category)
        let session = BreakSession(type: type, exercise: pool.isEmpty ? nil : pool[min(exerciseIndex, pool.count - 1)], isPreview: false, strict: false)
        session.remaining = session.total * fraction
        return session
    }
}

// MARK: - Sahneler

private struct ShowcaseBackdrop: View {
    var body: some View {
        // Işık lekeleri overlay içinde: yerleşimi büyütmesinler.
        LinearGradient(
            colors: [Color(hex: 0x150F3A), Color(hex: 0x1E1758), Color(hex: 0x33134F)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        .overlay {
            ZStack {
                GlowSpot(color: Color(hex: 0x3A5BFF).opacity(0.55), diameter: 1000).offset(x: -460, y: -280)
                GlowSpot(color: Color(hex: 0xFF4FA8).opacity(0.38), diameter: 900).offset(x: 520, y: 330)
                GlowSpot(color: Color(hex: 0x12B5F5).opacity(0.26), diameter: 640).offset(x: 320, y: -340)
            }
        }
        .clipped()
    }
}

private struct PopupCard: View {
    let session: BreakSession

    var body: some View {
        BreakCardView(session: session)
            .background { GlassPanelBackground(theme: session.type.theme, cornerRadius: 30) }
    }
}

private struct BannerCard: View {
    let session: BreakSession

    var body: some View {
        BannerBreakView(session: session)
            .frame(width: BannerBreakView.width + 20, height: 140)
    }
}

private struct MenuPanel: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        MenuBarView()
            .background(Color(hex: 0x14112B))
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.16), lineWidth: 1))
            .shadow(color: .black.opacity(0.5), radius: 44, y: 22)
    }
}

/// Üst görüntü: başlık, menü paneli, banner ve popup.
private struct HeroScene: View {
    var body: some View {
        ZStack {
            ShowcaseBackdrop()

            VStack(alignment: .leading, spacing: 0) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 112, height: 112)
                    .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
                Text(verbatim: "Mola")
                    .font(.system(size: 84, weight: .bold, design: .rounded))
                    .padding(.top, 22)
                Text(verbatim: "Rest your eyes.\nGet moving.")
                    .font(.system(size: 38, weight: .semibold, design: .rounded))
                    .lineSpacing(2)
                    .opacity(0.94)
                    .padding(.top, 6)
                Text(verbatim: "A native break reminder\nfor the macOS menu bar.")
                    .font(.system(size: 21, weight: .medium))
                    .lineSpacing(3)
                    .opacity(0.68)
                    .padding(.top, 22)
            }
            .foregroundStyle(.white)
            .frame(width: 480, alignment: .leading)
            .position(x: 100 + 240, y: 450)

            MenuPanel()
                .position(x: 845, y: 450)

            if let banner = Showcase.session(.movement, remaining: 0.62) {
                BannerCard(session: banner)
                    .position(x: 1222, y: 196)
            }
            if let popup = Showcase.session(.eyes, remaining: 0.65) {
                PopupCard(session: popup)
                    .position(x: 1222, y: 520)
            }
        }
        .frame(width: 1440, height: 900)
    }
}

/// Üç bildirim türü yan yana.
private struct RemindersScene: View {
    var body: some View {
        ZStack {
            ShowcaseBackdrop()
            HStack(alignment: .top, spacing: 0) {
                column("Banner", "A small banner in the corner.") {
                    if let session = Showcase.session(.movement, remaining: 0.62) {
                        BannerCard(session: session)
                    }
                }
                column("Popup", "A compact card in the middle of the screen.") {
                    if let session = Showcase.session(.eyes, remaining: 0.65, exerciseIndex: 1) {
                        PopupCard(session: session)
                    }
                }
                column("Full screen", "A blurred overlay on every display.") {
                    MiniScreen()
                }
            }
            .padding(.horizontal, 30)
        }
        .frame(width: 1440, height: 680)
    }

    private func column<Content: View>(_ title: String, _ caption: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            ZStack { content() }
                .frame(height: 470)
            Text(verbatim: title)
                .font(.system(size: 27, weight: .bold, design: .rounded))
            Text(verbatim: caption)
                .font(.system(size: 17, weight: .medium))
                .opacity(0.68)
                .padding(.top, 6)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
    }
}

/// Tam ekran molanın küçültülmüş hali: sahte bir masaüstünün üstünde.
private struct MiniScreen: View {
    private let virtual = CGSize(width: 1280, height: 860)
    private let scale: CGFloat = 440.0 / 1280.0

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        ZStack {
            FakeDesktop()
                .blur(radius: 26)
            if let session = Showcase.session(.movement, remaining: 0.62, exerciseIndex: 3) {
                OverlayBreakView(session: session)
            }
        }
        .frame(width: virtual.width, height: virtual.height)
        .clipped()
        .scaleEffect(scale)
        .frame(width: virtual.width * scale, height: virtual.height * scale)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.22), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.5), radius: 34, y: 18)
    }
}

/// Bulanıklaştırılacak, kişisel içerik taşımayan sahte masaüstü.
private struct FakeDesktop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x2A5BD7), Color(hex: 0x2FB6C9), Color(hex: 0xF2A65A)], startPoint: .topLeading, endPoint: .bottomTrailing)
            RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0xF4F5F8)).frame(width: 700, height: 500).offset(x: -170, y: 20)
            RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0x23262E)).frame(width: 480, height: 400).offset(x: 300, y: 110)
            Rectangle().fill(Color(hex: 0xDCE2EC)).frame(width: 700, height: 46).offset(x: -170, y: -207)
        }
    }
}
#endif
