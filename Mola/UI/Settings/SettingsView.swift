import SwiftUI

enum SettingsWindow {
    static let id = "settings"
}

enum SettingsPage: String, CaseIterable, Identifiable {
    case general, breaks, workHours, exercises, statistics, system, about
    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .general: "Genel"
        case .breaks: "Molalar"
        case .workHours: "Çalışma Saatleri"
        case .exercises: "Egzersizler"
        case .statistics: "İstatistik"
        case .system: "Sistem"
        case .about: "Hakkında"
        }
    }

    var subtitle: LocalizedStringResource {
        switch self {
        case .general: "Menü çubuğu, uyarılar ve görünüm."
        case .breaks: "Mola türleri: sıklık, süre, bildirim ve ses."
        case .workHours: "Hatırlatmalar yalnızca bu saatlerde gelir."
        case .exercises: "Mola ekranında gösterilen öneriler."
        case .statistics: "Bugün, son 7 gün ve serin."
        case .system: "Otomatik başlatma ve boşta kalma algılama."
        case .about: "Sürüm ve geliştirici."
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .breaks: "cup.and.saucer.fill"
        case .workHours: "calendar.badge.clock"
        case .exercises: "figure.cooldown"
        case .statistics: "chart.bar.fill"
        case .system: "macwindow"
        case .about: "info.circle.fill"
        }
    }

    var colors: [Color] {
        switch self {
        case .general: ColorTheme.violet.colors
        case .breaks: ColorTheme.ocean.colors
        case .workHours: ColorTheme.amber.colors
        case .exercises: ColorTheme.sunset.colors
        case .statistics: ColorTheme.mint.colors
        case .system: ColorTheme.rose.colors
        case .about: Brand.colors
        }
    }
}

struct SettingsView: View {
    @Environment(AppState.self) private var app

    private var page: SettingsPage { app.settingsPage }

    private var selection: Binding<SettingsPage?> {
        Binding(get: { app.settingsPage }, set: { if let new = $0 { app.settingsPage = new } })
    }

    var body: some View {
        NavigationSplitView {
            List(SettingsPage.allCases, selection: selection) { item in
                HStack(spacing: 10) {
                    GlossyIcon(symbol: item.symbol, colors: item.colors, size: 26)
                    Text(item.title)
                        .font(.system(size: 13.5, weight: .medium))
                }
                .padding(.vertical, 3)
                .tag(item)
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 215, max: 240)
        } detail: {
            VStack(spacing: 0) {
                PageHero(page: page)
                Group {
                    switch page {
                    case .general: GeneralSettingsPage()
                    case .breaks: BreaksSettingsPage()
                    case .workHours: WorkHoursSettingsPage()
                    case .exercises: ExercisesSettingsPage()
                    case .statistics: StatisticsSettingsPage()
                    case .system: SystemSettingsPage()
                    case .about: AboutSettingsPage()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle(Text(page.title))
        }
        .frame(minWidth: 860, minHeight: 620)
    }
}

/// Her sayfanın üstündeki gradyan başlık.
private struct PageHero: View {
    var page: SettingsPage

    var body: some View {
        HStack(spacing: 14) {
            GlossyIcon(symbol: page.symbol, colors: page.colors, size: 48)
                .overlay(
                    RoundedRectangle(cornerRadius: 48 * 0.28, style: .continuous)
                        .strokeBorder(.white.opacity(0.45), lineWidth: 1)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(page.title)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                Text(page.subtitle)
                    .font(.system(size: 13))
                    .opacity(0.85)
            }
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(18)
        .background {
            ZStack {
                LinearGradient(colors: page.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                GlowSpot(color: .white.opacity(0.34), diameter: 380).offset(x: 260, y: -70)
                GlowSpot(color: .black.opacity(0.26), diameter: 420).offset(x: -260, y: 90)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: page.colors[1].opacity(0.35), radius: 18, y: 8)
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .animation(.easeInOut(duration: 0.35), value: page)
    }
}

// MARK: - Genel

struct GeneralSettingsPage: View {
    @Environment(AppState.self) private var app

    var body: some View {
        @Bindable var store = app.settings
        Form {
            Section("Menü çubuğu") {
                Toggle("Kalan süreyi menü çubuğunda göster", isOn: $store.value.showMenuBarCountdown)
                Toggle("Dock ikonunu göster", isOn: $store.value.showDockIcon)
            }

            Section("Mola") {
                Toggle("Moladan önce uyar", isOn: $store.value.preWarningEnabled)
                Picker("Uyarı süresi", selection: $store.value.preWarningSeconds) {
                    ForEach([10, 15, 30, 60], id: \.self) { seconds in
                        Text(TimeText.duration(seconds: seconds)).tag(seconds)
                    }
                }
                .disabled(!store.value.preWarningEnabled)
                Toggle(isOn: $store.value.strictMode) {
                    Text("Strict mode")
                    Text("Mola süresince Atla, Ertele ve Bitir kapalıdır.")
                }
            }

            Section("Mola bitince") {
                Toggle("Ses çal", isOn: $store.value.endSoundEnabled)
                SoundPicker(title: "Ses", selection: $store.value.endSoundName)
                    .disabled(!store.value.endSoundEnabled)
            }

            Section("Görünüm") {
                Toggle(isOn: $store.value.reduceAnimations) {
                    Text("Animasyonları azalt")
                    Text("Sistemdeki “Hareketi azalt” ayarı açıksa animasyonlar ayrıca azaltılır.")
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// Ses seçimi ve dinleme butonu.
struct SoundPicker: View {
    var title: LocalizedStringKey
    @Binding var selection: String

    var body: some View {
        HStack {
            Picker(title, selection: $selection) {
                ForEach(Defaults.soundNames, id: \.self) { name in
                    Text(verbatim: name).tag(name)
                }
            }
            Button {
                SoundPlayer.play(selection)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
            }
            .help("Sesi dinle")
        }
    }
}

// MARK: - Molalar

struct BreaksSettingsPage: View {
    @Environment(AppState.self) private var app
    @State private var selectedID: UUID?
    @State private var confirmDelete = false

    private var types: [BreakType] { app.settings.value.breakTypes }
    private var currentID: UUID? { selectedID ?? types.first?.id }

    var body: some View {
        VStack(spacing: 0) {
            typeBar
            if let id = currentID, let binding = binding(for: id) {
                BreakTypeEditor(type: binding) {
                    confirmDelete = true
                }
                .id(id)
            } else {
                ContentUnavailableView("Mola türü yok", systemImage: "cup.and.saucer")
            }
        }
        .confirmationDialog(
            "Bu mola türü silinsin mi?",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Sil", role: .destructive) { deleteCurrent() }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Silinen mola türü geri getirilemez.")
        }
    }

    private var typeBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(types) { type in
                    let selected = type.id == currentID
                    Button {
                        selectedID = type.id
                    } label: {
                        HStack(spacing: 8) {
                            GlossyIcon(symbol: type.symbol, theme: type.theme, size: 24)
                            Text(type.title.isEmpty ? String(localized: "Adsız") : type.title)
                                .font(.system(size: 13, weight: .semibold))
                                .lineLimit(1)
                            if !type.isEnabled {
                                Image(systemName: "pause.circle.fill")
                                    .foregroundStyle(.secondary)
                                    .help("Kapalı")
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            selected ? AnyShapeStyle(type.theme.primary.opacity(0.18)) : AnyShapeStyle(.primary.opacity(0.05)),
                            in: Capsule()
                        )
                        .overlay(Capsule().strokeBorder(selected ? type.theme.primary.opacity(0.7) : .clear, lineWidth: 1.5))
                        .contentShape(Capsule())
                        .hoverHighlight(Capsule(), strength: selected ? 0.04 : 0.08)
                    }
                    .buttonStyle(.plain)
                    .focusable(false)
                }
                Button {
                    addType()
                } label: {
                    Label("Mola türü ekle", systemImage: "plus")
                        .font(.system(size: 13, weight: .semibold))
                }
                .buttonStyle(SoftButtonStyle(onDark: false, compact: true))
                .focusable(false)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
        }
    }

    private func binding(for id: UUID) -> Binding<BreakType>? {
        guard let current = types.first(where: { $0.id == id }) else { return nil }
        let store = app.settings
        return Binding(
            get: { store.value.breakTypes.first { $0.id == id } ?? current },
            set: { new in
                if let index = store.value.breakTypes.firstIndex(where: { $0.id == id }) {
                    store.value.breakTypes[index] = new
                }
            }
        )
    }

    private func addType() {
        let new = BreakType(
            title: String(localized: "Yeni mola"),
            message: "",
            intervalMinutes: 60,
            durationSeconds: 60,
            style: .banner,
            theme: .mint,
            symbol: "drop.fill",
            category: .general
        )
        app.settings.value.breakTypes.append(new)
        selectedID = new.id
    }

    private func deleteCurrent() {
        guard let id = currentID else { return }
        app.settings.value.breakTypes.removeAll { $0.id == id && !$0.isBuiltIn }
        selectedID = nil
    }
}

private struct BreakTypeEditor: View {
    @Binding var type: BreakType
    var onDelete: () -> Void
    @Environment(AppState.self) private var app

    private var minutesPart: Binding<Int> {
        Binding(
            get: { type.durationSeconds / 60 },
            set: { type.durationSeconds = max(5, max(0, $0) * 60 + type.durationSeconds % 60) }
        )
    }

    private var secondsPart: Binding<Int> {
        Binding(
            get: { type.durationSeconds % 60 },
            set: { type.durationSeconds = max(5, (type.durationSeconds / 60) * 60 + min(59, max(0, $0))) }
        )
    }

    var body: some View {
        Form {
            Section {
                Toggle("Açık", isOn: $type.isEnabled)
                TextField("Başlık", text: $type.title)
                TextField("Mesaj", text: $type.message, axis: .vertical)
                    .lineLimit(1...3)
            }

            Section("Zamanlama") {
                LabeledContent("Sıklık") {
                    HStack(spacing: 6) {
                        TextField("", value: $type.intervalMinutes, format: .number)
                            .labelsHidden()
                            .multilineTextAlignment(.trailing)
                            .frame(width: 56)
                        Text("dakikada bir")
                        Stepper("", value: $type.intervalMinutes, in: 1...480).labelsHidden()
                    }
                }
                LabeledContent("Süre") {
                    HStack(spacing: 6) {
                        TextField("", value: minutesPart, format: .number)
                            .labelsHidden()
                            .multilineTextAlignment(.trailing)
                            .frame(width: 44)
                        Text("dk")
                        TextField("", value: secondsPart, format: .number)
                            .labelsHidden()
                            .multilineTextAlignment(.trailing)
                            .frame(width: 44)
                        Text("sn")
                        Stepper("", value: $type.durationSeconds, in: 5...3600, step: type.durationSeconds < 120 ? 5 : 30)
                            .labelsHidden()
                    }
                }
            }

            Section("Bildirim") {
                Picker("Bildirim türü", selection: $type.style) {
                    ForEach(NotificationStyle.allCases) { style in
                        Label {
                            Text(style.name)
                        } icon: {
                            Image(systemName: style.symbol)
                        }
                        .tag(style)
                    }
                }
                .pickerStyle(.segmented)
                Toggle("Mola başlarken ses çal", isOn: $type.soundEnabled)
                SoundPicker(title: "Ses", selection: $type.soundName)
                    .disabled(!type.soundEnabled)
            }

            Section("Görünüm") {
                LabeledContent("Renk teması") {
                    HStack(spacing: 8) {
                        ForEach(ColorTheme.allCases) { theme in
                            Button {
                                type.theme = theme
                            } label: {
                                Circle()
                                    .fill(theme.gradient)
                                    .frame(width: 24, height: 24)
                                    .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1))
                                    .padding(3)
                                    .overlay(Circle().strokeBorder(type.theme == theme ? theme.primary : .clear, lineWidth: 2))
                                    .hoverHighlight(Circle(), scale: 1.12, strength: 0)
                            }
                            .buttonStyle(.plain)
                            .help(Text(theme.name))
                        }
                    }
                }
                LabeledContent("İkon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 6), count: 10), spacing: 6) {
                        ForEach(Defaults.symbolChoices, id: \.self) { symbol in
                            Button {
                                type.symbol = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.system(size: 13, weight: .semibold))
                                    .frame(width: 30, height: 30)
                                    .foregroundStyle(type.symbol == symbol ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                                    .background(
                                        type.symbol == symbol ? AnyShapeStyle(type.theme.gradient) : AnyShapeStyle(.primary.opacity(0.06)),
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    )
                                    .hoverHighlight(RoundedRectangle(cornerRadius: 8, style: .continuous), scale: 1.06, strength: 0.1)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(width: 10 * 30 + 9 * 6)
                }
                Picker(selection: $type.category) {
                    ForEach(ExerciseCategory.allCases) { category in
                        Text(category.name).tag(category)
                    }
                } label: {
                    Text("Egzersiz grubu")
                    Text("Mola ekranındaki öneriler bu gruptan seçilir.")
                }
            }

            Section {
                HStack {
                    Button {
                        app.scheduler.preview(type)
                    } label: {
                        Label("Dene", systemImage: "play.fill")
                    }
                    .buttonStyle(.glassProminent)
                    .tint(type.theme.accent)
                    Spacer()
                    if !type.isBuiltIn {
                        Button(role: .destructive, action: onDelete) {
                            Label("Mola türünü sil", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}
