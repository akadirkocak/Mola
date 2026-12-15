import Charts
import SwiftUI

// MARK: - Çalışma saatleri

struct WorkHoursSettingsPage: View {
    @Environment(AppState.self) private var app

    /// Günler, sistemin hafta başlangıcına göre sıralanır (tr/de: Pazartesi).
    private var orderedWeekdays: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    var body: some View {
        @Bindable var store = app.settings
        Form {
            Section {
                Toggle(isOn: $store.value.workHoursEnabled) {
                    Text("Yalnızca çalışma saatlerinde hatırlat")
                    Text("Kapalıyken hatırlatmalar her gün, her saatte gelir.")
                }
            }

            Section("Günler") {
                ForEach(orderedWeekdays, id: \.self) { weekday in
                    if let index = store.value.workHours.firstIndex(where: { $0.weekday == weekday }) {
                        DayRow(day: $store.value.workHours[index])
                    }
                }
            }
            .disabled(!store.value.workHoursEnabled)

            Section {
                HStack {
                    Text(todayText)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Pzt–Cum 08:00–18:00 yap") {
                        store.value.workHours = AppSettings.defaultWorkHours
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var todayText: String {
        let settings = app.settings.value
        guard settings.workHoursEnabled else { return String(localized: "Şu an: her zaman açık.") }
        return settings.isWithinWorkHours(Date())
            ? String(localized: "Şu an: çalışma saati içinde.")
            : String(localized: "Şu an: çalışma saati dışında.")
    }
}

private struct DayRow: View {
    @Binding var day: DaySchedule

    private var name: String {
        let symbols = Calendar.current.standaloneWeekdaySymbols
        return symbols[(day.weekday - 1) % symbols.count].capitalized
    }

    var body: some View {
        HStack(spacing: 12) {
            Toggle(isOn: $day.isEnabled) {
                Text(verbatim: name)
                    .frame(width: 110, alignment: .leading)
            }
            .toggleStyle(.switch)
            Spacer()
            if day.isEnabled {
                DatePicker("Başlangıç", selection: time(\.startMinutes), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                Text(verbatim: "–").foregroundStyle(.secondary)
                DatePicker("Bitiş", selection: time(\.endMinutes), displayedComponents: .hourAndMinute)
                    .labelsHidden()
            } else {
                Text("Hatırlatma yok")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 26)
    }

    /// Dakika (0–1439) ↔ bugünün o saati.
    private func time(_ keyPath: WritableKeyPath<DaySchedule, Int>) -> Binding<Date> {
        Binding(
            get: {
                let minutes = day[keyPath: keyPath]
                return Calendar.current.date(bySettingHour: min(23, minutes / 60), minute: minutes % 60, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                var value = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
                // Başlangıç bitişten önce kalsın.
                if keyPath == \DaySchedule.startMinutes {
                    value = min(value, day.endMinutes - 1)
                } else {
                    value = max(value, day.startMinutes + 1)
                }
                day[keyPath: keyPath] = max(0, min(1439, value))
            }
        )
    }
}

// MARK: - Egzersizler

struct ExercisesSettingsPage: View {
    @Environment(AppState.self) private var app
    @State private var category: ExerciseCategory = .eyes
    @State private var pendingDelete: Exercise?
    @State private var confirmReset = false

    private var items: [Exercise] { app.settings.exercises(in: category) }

    var body: some View {
        Form {
            Section {
                Picker("Grup", selection: $category) {
                    ForEach(ExerciseCategory.allCases) { category in
                        Text(category.name).tag(category)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            } footer: {
                Text("Mola ekranında her seferinde bu listeden farklı bir öneri gösterilir. Kapalı olanlar gösterilmez.")
            }

            Section {
                if items.isEmpty {
                    Text("Bu grupta öneri yok. Mola ekranında yalnızca molanın mesajı görünür.")
                        .foregroundStyle(.secondary)
                }
                ForEach(items) { item in
                    if let binding = binding(for: item.id) {
                        ExerciseRow(exercise: binding, theme: category.theme) {
                            pendingDelete = item
                        }
                    }
                }
                Button {
                    add()
                } label: {
                    Label("Öneri ekle", systemImage: "plus.circle.fill")
                }
            }

            Section {
                HStack {
                    Spacer()
                    Button("Varsayılan önerilere dön") { confirmReset = true }
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog(
            "Bu öneri silinsin mi?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Sil", role: .destructive) {
                if let id = pendingDelete?.id {
                    app.settings.value.exercises.removeAll { $0.id == id }
                }
                pendingDelete = nil
            }
            Button("Vazgeç", role: .cancel) { pendingDelete = nil }
        } message: {
            Text(verbatim: pendingDelete?.text ?? "")
        }
        .confirmationDialog(
            "Bütün öneriler varsayılana dönsün mü?",
            isPresented: $confirmReset,
            titleVisibility: .visible
        ) {
            Button("Varsayılana dön", role: .destructive) {
                app.settings.value.exercises = Defaults.exercises()
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Kendi eklediğin ve değiştirdiğin öneriler silinir.")
        }
    }

    private func binding(for id: UUID) -> Binding<Exercise>? {
        guard let current = app.settings.value.exercises.first(where: { $0.id == id }) else { return nil }
        let store = app.settings
        return Binding(
            get: { store.value.exercises.first { $0.id == id } ?? current },
            set: { new in
                if let index = store.value.exercises.firstIndex(where: { $0.id == id }) {
                    store.value.exercises[index] = new
                }
            }
        )
    }

    private func add() {
        app.settings.value.exercises.append(
            Exercise(category: category, text: String(localized: "Yeni öneri"), symbol: category.symbol)
        )
    }
}

private struct ExerciseRow: View {
    @Binding var exercise: Exercise
    var theme: ColorTheme
    var onDelete: () -> Void
    @State private var pickingSymbol = false

    var body: some View {
        HStack(spacing: 10) {
            Button {
                pickingSymbol = true
            } label: {
                GlossyIcon(symbol: exercise.symbol, theme: theme, size: 26)
                    .hoverHighlight(RoundedRectangle(cornerRadius: 7, style: .continuous), scale: 1.12, strength: 0)
            }
            .buttonStyle(.plain)
            .help("İkonu değiştir")
            .popover(isPresented: $pickingSymbol, arrowEdge: .leading) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 6), count: 6), spacing: 6) {
                    ForEach(Defaults.exerciseSymbols, id: \.self) { symbol in
                        Button {
                            exercise.symbol = symbol
                            pickingSymbol = false
                        } label: {
                            Image(systemName: symbol)
                                .font(.system(size: 14, weight: .semibold))
                                .frame(width: 32, height: 32)
                                .foregroundStyle(exercise.symbol == symbol ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                                .background(
                                    exercise.symbol == symbol ? AnyShapeStyle(theme.gradient) : AnyShapeStyle(.primary.opacity(0.06)),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                                .hoverHighlight(RoundedRectangle(cornerRadius: 8, style: .continuous), scale: 1.06, strength: 0.1)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
            }

            TextField("Öneri", text: $exercise.text, axis: .vertical)
                .labelsHidden()
                .textFieldStyle(.plain)
                .lineLimit(1...3)
                .opacity(exercise.isEnabled ? 1 : 0.5)

            Toggle("Açık", isOn: $exercise.isEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("Öneriyi sil")
        }
    }
}

// MARK: - İstatistik

struct StatisticsSettingsPage: View {
    @Environment(AppState.self) private var app
    @State private var confirmReset = false

    private enum Kind: String, CaseIterable {
        case taken, skipped, snoozed

        var label: String {
            switch self {
            case .taken: String(localized: "Alınan")
            case .skipped: String(localized: "Atlanan")
            case .snoozed: String(localized: "Ertelenen")
            }
        }

        var color: Color {
            switch self {
            case .taken: Color(hex: 0x1FBF75)
            case .skipped: Color(hex: 0xFF8A3D)
            case .snoozed: Color(hex: 0x4A6CFF)
            }
        }
    }

    private struct Bar: Identifiable {
        let date: Date
        let kind: Kind
        let count: Int
        var id: String { "\(date.timeIntervalSince1970)-\(kind.rawValue)" }
    }

    private var bars: [Bar] {
        app.stats.lastSevenDays().flatMap { entry in
            [
                Bar(date: entry.date, kind: .taken, count: entry.stats.taken),
                Bar(date: entry.date, kind: .skipped, count: entry.stats.skipped),
                Bar(date: entry.date, kind: .snoozed, count: entry.stats.snoozed),
            ]
        }
    }

    var body: some View {
        let today = app.stats.today
        let streak = app.stats.streak()
        let hasData = bars.contains { $0.count > 0 }

        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    StatCard(value: today.taken, label: "Alınan", symbol: "checkmark.circle.fill", colors: ColorTheme.mint.colors)
                    StatCard(value: today.skipped, label: "Atlanan", symbol: "forward.end.circle.fill", colors: ColorTheme.amber.colors)
                    StatCard(value: today.snoozed, label: "Ertelenen", symbol: "clock.fill", colors: ColorTheme.violet.colors)
                    StatCard(value: streak, label: "Gün seri", symbol: "flame.fill", colors: ColorTheme.sunset.colors)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Son 7 gün")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                    if hasData {
                        Chart(bars) { bar in
                            BarMark(
                                x: .value("Gün", bar.date, unit: .day),
                                y: .value("Mola", bar.count)
                            )
                            .foregroundStyle(by: .value("Tür", bar.kind.label))
                            .cornerRadius(4)
                        }
                        .chartForegroundStyleScale(
                            domain: Kind.allCases.map(\.label),
                            range: Kind.allCases.map(\.color)
                        )
                        .chartXAxis {
                            AxisMarks(values: .stride(by: .day)) { _ in
                                AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                            }
                        }
                        .chartYAxis {
                            AxisMarks(position: .leading) { _ in
                                AxisGridLine().foregroundStyle(.primary.opacity(0.08))
                                AxisValueLabel()
                            }
                        }
                        .chartLegend(position: .bottom, alignment: .leading)
                        .frame(height: 230)
                    } else {
                        ContentUnavailableView(
                            "Henüz kayıt yok",
                            systemImage: "chart.bar",
                            description: Text("İlk molandan sonra grafik burada görünür.")
                        )
                        .frame(height: 230)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(cornerRadius: 22)

                HStack {
                    Text("Seri: en az bir mola alınan ardışık günler. Atlanan ve ertelenen molalar seriyi bozmaz.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("İstatistikleri sıfırla", role: .destructive) { confirmReset = true }
                }
            }
            .padding(20)
        }
        .confirmationDialog(
            "Bütün istatistikler silinsin mi?",
            isPresented: $confirmReset,
            titleVisibility: .visible
        ) {
            Button("Sıfırla", role: .destructive) { app.stats.reset() }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Bu işlem geri alınamaz.")
        }
    }
}

private struct StatCard: View {
    var value: Int
    var label: LocalizedStringKey
    var symbol: String
    var colors: [Color]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GlossyIcon(symbol: symbol, colors: colors, size: 34)
            Text(value, format: .number)
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 20, tint: colors[1].opacity(0.12))
    }
}

// MARK: - Sistem

struct SystemSettingsPage: View {
    @Environment(AppState.self) private var app
    @State private var loginItem = LoginItem()
    @State private var language = AppLanguage.current
    @State private var initialLanguage = AppLanguage.current
    @State private var languageChanged = false

    var body: some View {
        @Bindable var store = app.settings
        Form {
            Section("Başlangıç") {
                Toggle(isOn: Binding(get: { loginItem.isEnabled }, set: { loginItem.setEnabled($0) })) {
                    Text("Girişte otomatik başlat")
                    Text("Mac'te oturum açınca Mola kendiliğinden çalışır.")
                }
                if loginItem.needsApproval {
                    HStack {
                        Label("Sistem Ayarları'nda onay bekliyor.", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Spacer()
                        Button("Giriş Öğeleri'ni aç") { loginItem.openSystemSettings() }
                    }
                }
                if let error = loginItem.errorText {
                    Label {
                        Text(verbatim: error)
                    } icon: {
                        Image(systemName: "xmark.octagon.fill")
                    }
                    .foregroundStyle(.red)
                }
            }

            Section("Boşta kalma") {
                Toggle(isOn: $store.value.idleDetectionEnabled) {
                    Text("Boşta kalmayı mola say")
                    Text("Fare ve klavye yeterince uzun süre kullanılmazsa o molanın sayacı sıfırlanır.")
                }
                Picker(selection: $store.value.idleMinimumSeconds) {
                    Text("Mola süresi kadar").tag(0)
                    ForEach([60, 120, 300, 600], id: \.self) { seconds in
                        Text(TimeText.duration(seconds: seconds)).tag(seconds)
                    }
                } label: {
                    Text("En az boşta kalma süresi")
                    Text("20 saniyelik göz molası, okurken sürekli sıfırlanmasın diye bu süreden kısa boşluklar sayılmaz.")
                }
                .disabled(!store.value.idleDetectionEnabled)
            }

            Section("Ekran kilidi ve uyku") {
                Label {
                    Text("Ekran kilitlenince veya Mac uyuyunca sayaçlar durur. Dönüşte, uzakta geçen süre bir molanın süresini karşılıyorsa o molanın sayacı sıfırdan başlar.")
                        .foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "lock.fill").foregroundStyle(.secondary)
                }
            }

            Section("Uygulama") {
                Picker(selection: $language) {
                    Text("Sistem dili").tag(AppLanguage.system)
                    Text(verbatim: "Türkçe").tag(AppLanguage.turkish)
                    Text(verbatim: "Deutsch").tag(AppLanguage.german)
                    Text(verbatim: "English").tag(AppLanguage.english)
                } label: {
                    Text("Dil")
                    Text("Değişiklik Mola yeniden başlatılınca geçerli olur.")
                }
                .onChange(of: language) { _, new in
                    new.apply()
                    languageChanged = new != initialLanguage
                }
                if languageChanged {
                    HStack {
                        Spacer()
                        Button("Şimdi yeniden başlat") { app.relaunch() }
                    }
                }
                HStack {
                    Spacer()
                    Button("Mola'dan çık") { app.quit() }
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { loginItem.refresh() }
    }
}

// MARK: - Hakkında

struct AboutSettingsPage: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 112, height: 112)
                    .shadow(color: Brand.colors[1].opacity(0.35), radius: 18, y: 8)

                VStack(spacing: 4) {
                    Text(verbatim: "Mola")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                    Text("Düzenli molalar için küçük bir yardımcı.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 0) {
                    row("Sürüm") {
                        Text(verbatim: AppInfo.version)
                    }
                    Divider().padding(.leading, 16)
                    row("Build") {
                        Text(verbatim: AppInfo.build).monospacedDigit()
                    }
                    Divider().padding(.leading, 16)
                    row("GitHub") {
                        Link(destination: AppInfo.githubURL) {
                            HStack(spacing: 4) {
                                Text(verbatim: AppInfo.githubLabel)
                                Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .bold))
                            }
                        }
                    }
                }
                .frame(maxWidth: 440)
                .glassCard(cornerRadius: 18)

                Text("\(AppInfo.developer) tarafından geliştirildi")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.vertical, 28)
        }
    }

    private func row<Value: View>(_ title: LocalizedStringKey, @ViewBuilder value: () -> Value) -> some View {
        HStack {
            Text(title)
            Spacer()
            value().foregroundStyle(.secondary)
        }
        .font(.system(size: 13.5))
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }
}

/// Uygulamanın dili. "Sistem" dışındaki seçim yalnızca Mola'yı etkiler.
enum AppLanguage: String {
    case system, turkish, german, english

    private static let key = "AppleLanguages"

    static var current: AppLanguage {
        // Yalnızca Mola'nın kendi kaydına bakılır; sistemin dil listesi buraya karışmaz.
        let domain = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "") ?? [:]
        guard let first = (domain[key] as? [String])?.first else { return .system }
        if first.hasPrefix("tr") { return .turkish }
        if first.hasPrefix("de") { return .german }
        if first.hasPrefix("en") { return .english }
        return .system
    }

    func apply() {
        switch self {
        case .system: UserDefaults.standard.removeObject(forKey: Self.key)
        case .turkish: UserDefaults.standard.set(["tr"], forKey: Self.key)
        case .german: UserDefaults.standard.set(["de"], forKey: Self.key)
        case .english: UserDefaults.standard.set(["en"], forKey: Self.key)
        }
    }
}
