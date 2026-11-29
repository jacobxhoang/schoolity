import SwiftUI

/// Every screen pushed from Settings is reached by value, so the whole
/// navigation path stays one stack: a destination built by a `NavigationLink`
/// closure would sit outside that path, and the next push would land under it.
enum SettingsRoute: Hashable {
    case gradeColors, classAliases, classLink(String), accentColors, appearance, privacy
}

struct CustomizationView: View {
    var body: some View {
        List {
            Section("Customization") {
                NavigationLink(value: SettingsRoute.gradeColors) {
                    Label("Grade Colors", systemImage: "paintpalette.fill")
                }
                NavigationLink(value: SettingsRoute.classAliases) {
                    Label("Class Names and Icons", systemImage: "studentdesk")
                }
                NavigationLink(value: SettingsRoute.accentColors) {
                    Label("Accent Color", systemImage: "paintbrush.fill")
                }
            }

            Section("App") {
                NavigationLink(value: SettingsRoute.appearance) {
                    Label("Appearance", systemImage: "circle.lefthalf.filled")
                }
                NavigationLink(value: SettingsRoute.privacy) {
                    Label("Privacy & Connection", systemImage: "hand.raised.fill")
                }
            }

            Section {
                GradeNotificationSettings()
            } header: {
                Text("Notifications")
            } footer: {
                Text("Get alerts for newly graded assignments. Checks run while Schoolity is open and when iOS allows background refresh. Reopen and unlock Schoolity after a restart to resume checks.")
            }
        }
        .schoolityList()
        .navigationTitle("Settings")
        .schoolityNavigationChrome()
        .navigationDestination(for: SettingsRoute.self) { route in
            switch route {
            case .gradeColors: GradeColorsView()
            case .classAliases: ClassAliasesView()
            case .classLink(let title): ClassLinkPicker(title: title)
            case .accentColors: AccentColorsView()
            case .appearance: AppearanceView()
            case .privacy: PrivacyView()
            }
        }
    }
}

private struct GradeNotificationSettings: View {
    @Environment(GradeNotifications.self) private var notifications
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var requesting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Graded assignments", isOn: Binding(
                get: { notifications.enabled },
                set: { value in
                    requesting = true
                    Task { await notifications.setEnabled(value); requesting = false }
                }
            ))
            .disabled(requesting)
            .accessibilityIdentifier("settings.gradeNotifications")

            if requesting {
                ProgressView("Requesting permission…")
                    .font(SchoolityText.meta)
            }
            if notifications.permissionDenied {
                Text("Notifications are blocked in iOS Settings.")
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
                Button("Open notification settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .font(.subheadline.weight(.medium))
                .frame(minHeight: 44)
            }
            if let error = notifications.error {
                Text(error)
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
            }
        }
        .task(id: scenePhase) { await notifications.refreshPermission() }
    }
}

private struct AppearanceView: View {
    @Environment(CustomizationStore.self) private var customization

    var body: some View {
        List {
            Section {
                Picker("Appearance", selection: Binding(
                    get: { customization.settings.appearance ?? .system },
                    set: { value in customization.update { $0.appearance = value } }
                )) {
                    ForEach(AppearancePreference.allCases, id: \.self) { option in
                        Text(option.label).tag(option)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } footer: {
                Text("System follows the iPhone’s Light or Dark Mode, on the sign-in screens and in the workspace.")
            }
        }
        .schoolityList()
        .navigationTitle("Appearance")
        .schoolityNavigationChrome()
    }
}

private struct AccentColorsView: View {
    @Environment(CustomizationStore.self) private var customization

    var body: some View {
        List {
            Section {
                ColorPicker("Custom color", selection: Binding(
                    get: { customization.accentColor },
                    set: { color in customization.update { $0.accent = StoredColor(color) } }
                ), supportsOpacity: false)
                Button("Use Schoolity default") { customization.update { $0.accent = nil } }
            } footer: {
                Text("The default follows the website: black in Light Mode and near-white in Dark Mode. A chosen accent replaces it in the signed-in workspace.")
            }
            Section("Colors") {
                ForEach(NamedColor.accents) { choice in
                    Button {
                        customization.update { $0.accent = choice.stored }
                    } label: {
                        HStack(spacing: 12) {
                            Circle().fill(choice.stored.color).frame(width: 24, height: 24)
                            Text(choice.name).foregroundStyle(SchoolityPalette.ink)
                            Spacer()
                            if customization.settings.accent == choice.stored {
                                Image(systemName: "checkmark").foregroundStyle(SchoolityPalette.ink)
                            }
                        }
                    }
                }
            }
        }
        .schoolityList()
        .navigationTitle("Accent Color")
        .schoolityNavigationChrome()
    }
}

private struct GradeColorsView: View {
    @Environment(CustomizationStore.self) private var customization
    @State private var draft = CustomizationSettings()
    @State private var loaded = false

    var body: some View {
        List {
            Section {
                Toggle("Use custom grade colors", isOn: $draft.gradeColorsEnabled)
                ColorPicker("Default / ungraded", selection: Binding(
                    get: { draft.defaultGradeColor.color }, set: { draft.defaultGradeColor = StoredColor($0) }
                ), supportsOpacity: false)
            }
            Section {
                ForEach($draft.gradeRules) { $rule in
                    VStack(alignment: .leading, spacing: 12) {
                        Stepper("Minimum score: \(Int(rule.minimum))%", value: $rule.minimum, in: 0...100, step: 1)
                        ColorPicker("Color", selection: Binding(
                            get: { rule.color.color }, set: { rule.color = StoredColor($0) }
                        ), supportsOpacity: false)
                    }.padding(.vertical, 6)
                }
                .onDelete { draft.gradeRules.remove(atOffsets: $0) }
                Button("Add score threshold", systemImage: "plus") {
                    draft.gradeRules.append(GradeColorRule(minimum: 0, color: draft.defaultGradeColor))
                }
                Button("Reset grade colors", role: .destructive) {
                    draft.gradeColorsEnabled = false
                    draft.gradeRules = GradeColorRule.defaults
                    draft.defaultGradeColor = StoredColor(hex: 0x737373)
                }
            } header: { Text("Score thresholds") } footer: {
                Text("The highest threshold at or below a score determines its color. Swipe a threshold to delete it.")
            }
        }
        .schoolityList()
        .navigationTitle("Grade Colors")
        .schoolityNavigationChrome()
        .onAppear {
            if !loaded { draft = customization.settings; loaded = true }
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    customization.update {
                        $0.gradeColorsEnabled = draft.gradeColorsEnabled
                        $0.gradeRules = draft.gradeRules
                        $0.defaultGradeColor = draft.defaultGradeColor
                    }
                }
                .disabled(draft.gradeColorsEnabled == customization.settings.gradeColorsEnabled &&
                          draft.gradeRules == customization.settings.gradeRules &&
                          draft.defaultGradeColor == customization.settings.defaultGradeColor)
            }
        }
    }
}
