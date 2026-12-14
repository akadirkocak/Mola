import SwiftUI

// MARK: - Ortak kart (popup ve tam ekran)

/// Mola ekranının içeriği: başlık, geri sayım halkası, egzersiz önerisi ve butonlar.
struct BreakCardView: View {
    static let popupWidth: CGFloat = 420

    let session: BreakSession
    var large = false

    @Environment(AppState.self) private var app
    @ReducedMotion private var reducedMotion

    private var theme: ColorTheme { session.type.theme }
    private var ringSize: CGFloat { large ? 300 : 220 }

    var body: some View {
        VStack(spacing: large ? 28 : 20) {
            header
            ZStack {
                if session.finished {
                    CelebrationView(theme: theme, size: ringSize)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                } else {
                    ring.transition(.opacity)
                }
            }
            .frame(width: ringSize, height: ringSize)
            .animation(reducedMotion ? nil : .spring(duration: 0.5), value: session.finished)

            // Kart, mola bitince boy değiştirmesin diye alt bölümün yüksekliği sabit.
            VStack(spacing: large ? 22 : 16) {
                if session.finished {
                    finishedText
                } else {
                    exerciseBox
                    controls
                }
            }
            .frame(height: large ? 230 : 200)
        }
        .padding(large ? 44 : 30)
        .frame(width: large ? 560 : Self.popupWidth)
    }

    private var header: some View {
        VStack(spacing: 10) {
            GlossyIcon(symbol: session.type.symbol, theme: theme, size: large ? 64 : 52)
            Text(session.type.title)
                .font(.system(size: large ? 30 : 24, weight: .bold, design: .rounded))
            if session.isPreview {
                Text("Önizleme")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(.white.opacity(0.18), in: Capsule())
            }
        }
        .foregroundStyle(.white)
    }

    private var ring: some View {
        CountdownRing(progress: session.progress, theme: theme, lineWidth: large ? 18 : 14, breathing: true) {
            VStack(spacing: 2) {
                Text(TimeText.clock(session.remaining))
                    .font(.system(size: large ? 76 : 56, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(reducedMotion ? nil : .snappy, value: Int(session.remaining.rounded(.up)))
                Text("kaldı")
                    .font(.system(size: large ? 17 : 14, weight: .medium))
                    .opacity(0.7)
            }
            .foregroundStyle(.white)
        }
    }

    private var exerciseBox: some View {
        VStack(spacing: 8) {
            if let exercise = session.exercise {
                HStack(spacing: 12) {
                    Image(systemName: exercise.symbol)
                        .font(.system(size: large ? 22 : 18, weight: .semibold))
                        .foregroundStyle(theme.gradient)
                        .frame(width: 30)
                    Text(exercise.text)
                        .font(.system(size: large ? 18 : 15, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity)
                .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.white.opacity(0.18), lineWidth: 0.75)
                )
            }
            if !session.type.message.isEmpty {
                Text(session.type.message)
                    .font(.system(size: large ? 15 : 13))
                    .multilineTextAlignment(.center)
                    .opacity(0.72)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(.white)
    }

    @ViewBuilder
    private var controls: some View {
        if session.strict {
            Label("Strict mode açık: bu mola atlanamaz.", systemImage: "lock.fill")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
                .padding(.top, 4)
        } else if session.isPreview {
            Button("Kapat") { app.scheduler.end(.cancelled) }
                .buttonStyle(SoftButtonStyle())
        } else {
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    Button {
                        app.scheduler.end(.skipped)
                    } label: {
                        Label("Atla", systemImage: "forward.end.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SoftButtonStyle())

                    Button {
                        app.scheduler.end(.finishedEarly)
                    } label: {
                        Label("Bitir", systemImage: "checkmark").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SoftButtonStyle(colors: theme.colors))
                }

                HStack(spacing: 8) {
                    Label("Ertele", systemImage: "clock.arrow.circlepath")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                    Button("5 dk") { app.scheduler.end(.snoozed(minutes: 5)) }
                    Button("10 dk") { app.scheduler.end(.snoozed(minutes: 10)) }
                }
                .buttonStyle(SoftButtonStyle(compact: true))
            }
        }
    }

    private var finishedText: some View {
        VStack(spacing: 6) {
            Text("Molan bitti")
                .font(.system(size: large ? 30 : 24, weight: .bold, design: .rounded))
            Text("İyi çalışmalar, kaldığın yerden devam.")
                .font(.system(size: large ? 16 : 14))
                .opacity(0.75)
        }
        .foregroundStyle(.white)
        .transition(.opacity)
    }
}

// MARK: - Popup

struct PopupBreakView: View {
    let session: BreakSession
    @ReducedMotion private var reducedMotion
    @State private var appeared = false

    var body: some View {
        BreakCardView(session: session)
            .background { GlassPanelBackground(theme: session.type.theme, cornerRadius: 38) }
            .scaleEffect(appeared || reducedMotion ? 1 : 0.92)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear {
                withAnimation(reducedMotion ? nil : .spring(duration: 0.55, bounce: 0.3)) { appeared = true }
            }
    }
}

/// Koyu cam panel: arka planı bulanıklaştırır, tema rengini hafifçe karıştırır, renkli parlama verir.
struct GlassPanelBackground: View {
    var theme: ColorTheme
    var cornerRadius: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            BehindWindowBlur(material: .hudWindow, cornerRadius: cornerRadius)
            shape.fill(.black.opacity(0.22))
            shape.fill(
                LinearGradient(
                    colors: [theme.colors[0].opacity(0.62), theme.colors[1].opacity(0.34), theme.colors[2].opacity(0.26)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            shape.fill(LinearGradient(colors: [.white.opacity(0.14), .clear], startPoint: .top, endPoint: .center))
            shape.strokeBorder(
                LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom),
                lineWidth: 1
            )
        }
        .shadow(color: theme.glow.opacity(0.5), radius: 28, y: 10)
    }
}

// MARK: - Tam ekran

struct OverlayBreakView: View {
    let session: BreakSession
    @ReducedMotion private var reducedMotion
    @State private var drift = false
    @State private var appeared = false

    private var theme: ColorTheme { session.type.theme }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                BehindWindowBlur(material: .fullScreenUI)
                Color.black.opacity(0.42)
                blobs(in: geo.size)
                BreakCardView(session: session, large: true)
                    .background { cardGlass }
                    .scaleEffect(appeared || reducedMotion ? 1 : 0.94)
            }
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(reducedMotion ? nil : .spring(duration: 0.7, bounce: 0.25)) { appeared = true }
            guard !reducedMotion else { return }
            withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) { drift = true }
        }
    }

    /// Ortadaki cam kart: altta yarı saydam dolgu, üstünde Liquid Glass.
    private var cardGlass: some View {
        let shape = RoundedRectangle(cornerRadius: 48, style: .continuous)
        return ZStack {
            shape.fill(.black.opacity(0.22))
            shape.fill(LinearGradient(colors: [.white.opacity(0.16), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom))
            Color.clear.glassEffect(.regular.tint(theme.primary.opacity(0.18)), in: shape)
            shape.strokeBorder(
                LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom),
                lineWidth: 1
            )
        }
        .shadow(color: theme.glow.opacity(0.45), radius: 60)
    }

    /// Arkada yavaşça süzülen renk bulutları.
    private func blobs(in size: CGSize) -> some View {
        let d = max(size.width, size.height) * 0.95
        return ZStack {
            GlowSpot(color: theme.colors[0].opacity(0.75), diameter: d)
                .offset(x: drift ? -size.width * 0.28 : -size.width * 0.18, y: drift ? -size.height * 0.2 : -size.height * 0.3)
            GlowSpot(color: theme.colors[2].opacity(0.65), diameter: d * 0.85)
                .offset(x: drift ? size.width * 0.22 : size.width * 0.3, y: drift ? size.height * 0.28 : size.height * 0.16)
            GlowSpot(color: theme.colors[1].opacity(0.55), diameter: d * 0.7)
                .offset(x: drift ? size.width * 0.1 : -size.width * 0.06, y: drift ? -size.height * 0.05 : size.height * 0.1)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }
}

// MARK: - Banner

struct BannerBreakView: View {
    static let width: CGFloat = 390

    let session: BreakSession
    @Environment(AppState.self) private var app
    @ReducedMotion private var reducedMotion
    @State private var appeared = false

    private var theme: ColorTheme { session.type.theme }

    var body: some View {
        HStack(spacing: 14) {
            if session.finished {
                GlossyIcon(symbol: "checkmark", theme: theme, size: 54, circular: true)
                    .transition(.scale.combined(with: .opacity))
            } else {
                CountdownRing(progress: session.progress, theme: theme, lineWidth: 5) {
                    Text(TimeText.clock(session.remaining))
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
                .frame(width: 58, height: 58)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(session.finished ? String(localized: "Molan bitti") : session.type.title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Text(subtitle)
                    .font(.system(size: 12.5))
                    .opacity(0.8)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.white)

            Spacer(minLength: 0)

            if !session.finished, !session.strict {
                actions
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(width: Self.width)
        .background { GlassPanelBackground(theme: theme, cornerRadius: 26) }
        .animation(reducedMotion ? nil : .spring(duration: 0.45), value: session.finished)
        .offset(x: appeared || reducedMotion ? 0 : Self.width + 60)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, 14)
        .onAppear {
            withAnimation(reducedMotion ? nil : .spring(duration: 0.6, bounce: 0.25)) { appeared = true }
        }
    }

    private var subtitle: String {
        if session.finished { return String(localized: "İyi çalışmalar, kaldığın yerden devam.") }
        return session.exercise?.text ?? session.type.message
    }

    @ViewBuilder
    private var actions: some View {
        HStack(spacing: 6) {
            if session.isPreview {
                iconButton("xmark", help: "Kapat") { app.scheduler.end(.cancelled) }
            } else {
                iconButton("forward.end.fill", help: "Atla") { app.scheduler.end(.skipped) }
                iconButton("clock.arrow.circlepath", help: "5 dk ertele") { app.scheduler.end(.snoozed(minutes: 5)) }
                iconButton("checkmark", help: "Bitir") { app.scheduler.end(.finishedEarly) }
            }
        }
    }

    private func iconButton(_ symbol: String, help: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .frame(width: 16, height: 16)
        }
        .buttonStyle(SoftButtonStyle(compact: true, circular: true))
        .help(help)
    }
}

// MARK: - Mola yaklaşıyor

struct PreWarningView: View {
    static let width: CGFloat = 380

    @Environment(AppState.self) private var app
    @ReducedMotion private var reducedMotion
    @State private var appeared = false
    /// Kapanırken içerik boşalmasın diye son uyarı tutulur.
    @State private var last: PreWarning?

    var body: some View {
        let warning = app.scheduler.preWarning ?? last
        let theme = warning?.type.theme ?? .violet
        HStack(spacing: 12) {
            GlossyIcon(symbol: warning?.type.symbol ?? "bell.fill", theme: theme, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text("Mola yaklaşıyor")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                if let warning {
                    Text("\(warning.type.title) · \(warning.secondsLeft) sn sonra")
                        .font(.system(size: 12.5))
                        .monospacedDigit()
                        .opacity(0.8)
                        .lineLimit(1)
                }
            }
            .foregroundStyle(.white)
            Spacer(minLength: 0)
            if !app.settings.value.strictMode {
                Button("5 dk ertele") { app.scheduler.snoozeUpcoming(minutes: 5) }
                    .buttonStyle(SoftButtonStyle(compact: true))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: Self.width)
        .background { GlassPanelBackground(theme: theme, cornerRadius: 24) }
        .offset(y: appeared || reducedMotion ? 0 : -90)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, 12)
        .onAppear {
            last = app.scheduler.preWarning
            withAnimation(reducedMotion ? nil : .spring(duration: 0.5, bounce: 0.25)) { appeared = true }
        }
        .onChange(of: app.scheduler.preWarning) { _, new in
            if let new { last = new }
        }
    }
}
