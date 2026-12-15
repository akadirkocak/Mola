import os
import SwiftUI

/// Menü çubuğundaki ikon ve kalan süre.
struct MenuBarLabel: View {
    @Environment(AppState.self) private var app
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let scheduler = app.scheduler
        HStack(spacing: 4) {
            Image(systemName: symbol(scheduler))
            if app.settings.value.showMenuBarCountdown, let text = text(scheduler) {
                Text(text).monospacedDigit()
            }
        }
        .onAppear {
            // Etiket uygulama boyunca yaşar; pencere açma eylemini AppState'e verir.
            app.openSettingsWindow = { openWindow(id: SettingsWindow.id) }
        }
    }

    private func symbol(_ scheduler: BreakScheduler) -> String {
        switch scheduler.status {
        case .paused: "pause.circle"
        case .outsideWorkHours, .noBreaks: "moon.zzz"
        case .inBreak: scheduler.session?.type.symbol ?? "cup.and.saucer.fill"
        case .running, .away: scheduler.nextBreak?.symbol ?? "cup.and.saucer.fill"
        }
    }

    private func text(_ scheduler: BreakScheduler) -> String? {
        switch scheduler.status {
        case .running, .away:
            scheduler.nextBreak.map { TimeText.menuBar(scheduler.remaining($0)) }
        case .inBreak:
            scheduler.session.map { TimeText.clock($0.remaining) }
        case .paused, .outsideWorkHours, .noBreaks:
            nil
        }
    }
}

/// Menü çubuğu penceresi.
struct MenuBarView: View {
    static let width: CGFloat = 340

    @Environment(AppState.self) private var app
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @ReducedMotion private var reducedMotion
    @State private var panelAnchor = PanelAnchor()
    /// Panel penceresi gerçekten ekranda mı. Kapalıyken animasyonlar durur.
    @State private var panelVisible = false

    private var scheduler: BreakScheduler { app.scheduler }

    /// Menü çubuğu panelini kapatır (Ayarlar açılınca ya da mola başlatılınca).
    /// Önce SwiftUI'nin kendi yolu denenir; panel yine de açıksa pencere doğrudan kapatılır.
    private func closePanel() {
        let window = panelAnchor.view?.window
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            // Yedek yol: ölçümde (macOS 27.2) dismiss() tek başına yetti, burası çalışmadı.
            if let window, window.isVisible {
                window.close()
                menuLog.notice("menu panel closed through the window fallback")
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            VStack(spacing: 16) {
                mainButton
                breakRows
                pauseRow
                todayRow
            }
            .padding(16)
            Divider().opacity(0.5)
            footer
        }
        .frame(width: Self.width)
        .background { panelBackground }
        .background { PanelAnchorView(anchor: panelAnchor) { panelVisible = $0 } }
        .transaction { transaction in
            // Panel kapalıyken de görünüm canlı kalıyor; saniyelik güncellemeler animasyonsuz uygulanır.
            if !panelVisible { transaction.disablesAnimations = true }
        }
    }

    /// Panelin tamamını kaplayan derin gradyan; sıradaki molanın rengini hafifçe taşır.
    private var panelBackground: some View {
        let dark = colorScheme == .dark
        let base = dark
            ? [Color(hex: 0x1B1640), Color(hex: 0x15122E), Color(hex: 0x231544)]
            : [Color(hex: 0xF6F3FF), Color(hex: 0xEEF4FF), Color(hex: 0xFBF0FA)]
        return ZStack {
            LinearGradient(colors: base, startPoint: .top, endPoint: .bottom)
            GlowSpot(color: headerColors[1].opacity(dark ? 0.30 : 0.22), diameter: 420).offset(x: -110, y: -40)
            GlowSpot(color: Brand.colors[2].opacity(dark ? 0.22 : 0.16), diameter: 380).offset(x: 140, y: 250)
        }
        .opacity(dark ? 0.92 : 0.9)
        .animation(reducedMotion ? nil : .easeInOut(duration: 0.6), value: headerColors)
    }

    // MARK: Başlık

    private var headerColors: [Color] {
        switch scheduler.status {
        case .running, .away:
            scheduler.nextBreak?.theme.colors ?? Brand.colors
        case .inBreak:
            scheduler.session?.type.theme.colors ?? Brand.colors
        case .paused, .outsideWorkHours, .noBreaks:
            [Color(hex: 0x4A5578), Color(hex: 0x39415E), Color(hex: 0x6C6F93)]
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                statusChip
                Spacer()
                Text(verbatim: "Mola")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
            }

            HStack(alignment: .center, spacing: 12) {
                GlossyIcon(symbol: headerSymbol, colors: headerColors, size: 46)
                    .overlay(
                        RoundedRectangle(cornerRadius: 46 * 0.28, style: .continuous)
                            .strokeBorder(.white.opacity(0.5), lineWidth: 1)
                    )
                VStack(alignment: .leading, spacing: 1) {
                    Text(headerCaption)
                        .font(.system(size: 11.5, weight: .semibold))
                        .textCase(.uppercase)
                        .opacity(0.75)
                    Text(headerTitle)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }

            if let time = headerTime {
                Text(time)
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(reducedMotion ? nil : .snappy, value: time)
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if let detail = headerDetail {
                Text(detail)
                    .font(.system(size: 15, weight: .medium))
                    .opacity(0.9)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
            }

            if let progress = headerProgress {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.22))
                        Capsule().fill(.white)
                            .frame(width: max(6, geo.size.width * progress))
                            .shadow(color: .white.opacity(0.8), radius: 5)
                            .animation(reducedMotion ? nil : .linear(duration: 1), value: progress)
                    }
                }
                .frame(height: 6)
            }
        }
        .foregroundStyle(.white)
        .padding(16)
        .background {
            ZStack {
                LinearGradient(colors: headerColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                // Derinlik için iki ışık lekesi
                GlowSpot(color: .white.opacity(0.38), diameter: 300).offset(x: 130, y: -80)
                GlowSpot(color: .black.opacity(0.32), diameter: 340).offset(x: -130, y: 110)
            }
            .animation(reducedMotion ? nil : .easeInOut(duration: 0.6), value: headerColors)
        }
        .clipped()
    }

    private var statusChip: some View {
        switch scheduler.status {
        case .running, .away:
            StatusChip(text: "Çalışıyor", symbol: "play.fill", color: Color(hex: 0x5CFFB0))
        case .inBreak:
            StatusChip(text: "Mola sürüyor", symbol: "cup.and.saucer.fill", color: Color(hex: 0xFFE27A))
        case .paused:
            StatusChip(text: "Duraklatıldı", symbol: "pause.fill", color: Color(hex: 0xFFB45C))
        case .outsideWorkHours:
            StatusChip(text: "Çalışma saati dışı", symbol: "moon.fill", color: Color(hex: 0xB9C2FF))
        case .noBreaks:
            StatusChip(text: "Mola türü kapalı", symbol: "slash.circle", color: Color(hex: 0xFF8A8A))
        }
    }

    private var headerSymbol: String {
        switch scheduler.status {
        case .running, .away: scheduler.nextBreak?.symbol ?? "cup.and.saucer.fill"
        case .inBreak: scheduler.session?.type.symbol ?? "cup.and.saucer.fill"
        case .paused: "pause.fill"
        case .outsideWorkHours: "moon.zzz.fill"
        case .noBreaks: "slash.circle"
        }
    }

    private var headerCaption: LocalizedStringResource {
        switch scheduler.status {
        case .running, .away: "Sıradaki mola"
        case .inBreak: "Şu an"
        case .paused: "Hatırlatmalar"
        case .outsideWorkHours: "Hatırlatmalar"
        case .noBreaks: "Hatırlatmalar"
        }
    }

    private var headerTitle: String {
        switch scheduler.status {
        case .running, .away: scheduler.nextBreak?.title ?? ""
        case .inBreak: scheduler.session?.type.title ?? ""
        case .paused: String(localized: "Duraklatıldı")
        case .outsideWorkHours: String(localized: "Çalışma saati dışı")
        case .noBreaks: String(localized: "Kapalı")
        }
    }

    private var headerTime: String? {
        switch scheduler.status {
        case .running, .away: scheduler.nextBreak.map { TimeText.clock(scheduler.remaining($0)) }
        case .inBreak: scheduler.session.map { TimeText.clock($0.remaining) }
        default: nil
        }
    }

    private var headerDetail: String? {
        switch scheduler.status {
        case .paused(let until):
            let calendar = Calendar.current
            if calendar.isDateInToday(until) {
                return String(localized: "\(until.formatted(date: .omitted, time: .shortened)) saatine kadar hatırlatma yok.")
            }
            return String(localized: "Yarına kadar hatırlatma yok.")
        case .outsideWorkHours:
            return String(localized: "Çalışma saatlerinde otomatik devam eder.")
        case .noBreaks:
            return String(localized: "Ayarlardan en az bir mola türünü aç.")
        default:
            return nil
        }
    }

    private var headerProgress: Double? {
        switch scheduler.status {
        case .running, .away: scheduler.nextBreak.map { scheduler.progress($0) }
        case .inBreak: scheduler.session?.progress
        default: nil
        }
    }

    // MARK: Ana buton

    private var isPausedLike: Bool {
        if case .paused = scheduler.status { return true }
        return false
    }

    private var mainButton: some View {
        VStack(spacing: 2) {
            if isPausedLike {
                BigRoundButton(symbol: "play.fill", colors: Brand.colors, size: 84, pulsing: panelVisible) {
                    scheduler.resume()
                }
                Text("Devam et")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
            } else {
                BigRoundButton(
                    symbol: "cup.and.saucer.fill",
                    colors: scheduler.nextBreak?.theme.colors ?? Brand.colors,
                    size: 84,
                    pulsing: panelVisible
                ) {
                    scheduler.startNow()
                    closePanel()
                }
                .disabled(scheduler.session != nil || scheduler.enabledTypes.isEmpty)
                .opacity(scheduler.session != nil || scheduler.enabledTypes.isEmpty ? 0.45 : 1)
                Text("Şimdi mola ver")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Mola türleri

    private var breakRows: some View {
        VStack(spacing: 6) {
            ForEach(scheduler.enabledTypes) { type in
                BreakRow(type: type, onStart: closePanel)
            }
        }
    }

    // MARK: Duraklat

    private var pauseRow: some View {
        VStack(alignment: .leading, spacing: 7) {
            sectionTitle("Duraklat")
            HStack(spacing: 6) {
                pauseButton("30 dk") { scheduler.pause(for: 30 * 60) }
                pauseButton("1 saat") { scheduler.pause(for: 60 * 60) }
                pauseButton("Yarına kadar") { scheduler.pauseUntilTomorrow() }
            }
        }
    }

    private func pauseButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(SoftButtonStyle(onDark: false, compact: true))
    }

    // MARK: Bugün

    private var todayRow: some View {
        let today = app.stats.today
        let streak = app.stats.streak()
        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                sectionTitle("Bugün")
                Spacer()
                if streak > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(LinearGradient(colors: [Color(hex: 0xFFC233), Color(hex: 0xFF4F5E)], startPoint: .top, endPoint: .bottom))
                        Text("\(streak) gün seri")
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 6) {
                StatPill(value: today.taken, label: "Alınan", symbol: "checkmark.circle.fill", color: Color(hex: 0x1FBF75))
                StatPill(value: today.skipped, label: "Atlanan", symbol: "forward.end.circle.fill", color: Color(hex: 0xFF8A3D))
                StatPill(value: today.snoozed, label: "Ertelenen", symbol: "clock.fill", color: Color(hex: 0x4A6CFF))
            }
        }
    }

    private func sectionTitle(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .textCase(.uppercase)
            .foregroundStyle(.secondary)
    }

    // MARK: Alt satır

    private var footer: some View {
        HStack {
            Button {
                app.openSettingsWindow = { openWindow(id: SettingsWindow.id) }
                closePanel()
                app.showSettings()
            } label: {
                footerLabel("Ayarlar", symbol: "gearshape.fill")
            }
            Spacer()
            Button {
                app.quit()
            } label: {
                footerLabel("Çıkış", symbol: "power")
            }
        }
        .buttonStyle(.plain)
        .font(.system(size: 12.5, weight: .medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    private func footerLabel(_ title: LocalizedStringKey, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .contentShape(Capsule())
            .hoverHighlight(Capsule(), strength: 0.1)
    }
}

/// Bir mola türünün kalan süresi; üstüne gelince "şimdi başlat" butonu çıkar.
private struct BreakRow: View {
    let type: BreakType
    var onStart: () -> Void = {}
    @Environment(AppState.self) private var app
    @ReducedMotion private var reducedMotion
    @State private var hovering = false

    var body: some View {
        let scheduler = app.scheduler
        let progress = scheduler.progress(type)
        HStack(spacing: 10) {
            GlossyIcon(symbol: type.symbol, theme: type.theme, size: 30)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(type.title)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    Spacer()
                    Text(TimeText.clock(scheduler.remaining(type)))
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.primary.opacity(0.08))
                        Capsule().fill(type.theme.gradient)
                            .frame(width: max(4, geo.size.width * progress))
                            .animation(reducedMotion ? nil : .linear(duration: 1), value: progress)
                    }
                }
                .frame(height: 4)
            }
            Button {
                scheduler.startNow(type)
                onStart()
            } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(type.theme.gradient, in: Circle())
                    .hoverHighlight(Circle(), scale: 1.15, strength: 0)
            }
            .buttonStyle(PressScaleStyle())
            .help("Bu molayı şimdi başlat")
            .opacity(hovering && scheduler.session == nil ? 1 : 0)
            .disabled(scheduler.session != nil)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.primary.opacity(hovering ? 0.10 : 0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.07), lineWidth: 0.75))
        .onHoverAlways { hovering = $0 }
    }
}

private struct StatPill: View {
    var value: Int
    var label: LocalizedStringKey
    var symbol: String
    var color: Color

    var body: some View {
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 13))
                    .foregroundStyle(color)
                Text(value, format: .number)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(color.opacity(0.22), lineWidth: 0.75))
    }
}

private let menuLog = Logger(subsystem: "app.mola.Mola", category: "menu")

/// Panelin hangi pencerede durduğunu bulmak için görünmez bir çapa.
private final class PanelAnchor {
    weak var view: NSView?
}

private struct PanelAnchorView: NSViewRepresentable {
    let anchor: PanelAnchor
    var onVisibility: (Bool) -> Void

    func makeNSView(context: Context) -> PanelAnchorNSView {
        let view = PanelAnchorNSView()
        view.onVisibility = onVisibility
        anchor.view = view
        return view
    }

    func updateNSView(_ view: PanelAnchorNSView, context: Context) {
        view.onVisibility = onVisibility
        anchor.view = view
    }
}

/// Bulunduğu pencere ekranda görünür olunca / gizlenince haber verir.
private final class PanelAnchorNSView: NSView {
    var onVisibility: ((Bool) -> Void)?
    private var observer: NSObjectProtocol?
    private var lastReported: Bool?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        if let window {
            observer = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.report() }
            }
        }
        report()
    }

    private func report() {
        let visible = window?.occlusionState.contains(.visible) ?? false
        guard visible != lastReported else { return }
        lastReported = visible
        // Görünüm güncellemesi sırasında durum değiştirmemek için bir sonraki turda bildirilir.
        DispatchQueue.main.async { [weak self] in self?.onVisibility?(visible) }
    }
}
