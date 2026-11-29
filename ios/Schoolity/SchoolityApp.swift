import SwiftUI
import BackgroundTasks
import Foundation

@main
struct SchoolityApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = AppStore()
    @State private var customization = CustomizationStore()
    @State private var gradeNotifications = GradeNotifications.shared
    var body: some Scene {
        WindowGroup {
            ZStack {
                switch store.access {
                case .checking:
                    ProgressView("Opening Schoolity…")
                case .unavailable:
                    ContentUnavailableView {
                        Label("Can’t connect", systemImage: "wifi.exclamationmark")
                    } description: {
                        Text(store.startupError ?? "Check your connection and try again.")
                    } actions: {
                        Button("Try again") { Task { await store.restore() } }
                            .buttonStyle(SchoolityPrimaryButtonStyle())
                    }
                case .signedOut: LoginView()
                case .locked: SavedSignInView()
                case .signedIn: WorkspaceView()
                }
            }
            .tint(SchoolityStyle.accent)
            .environment(store)
            .environment(customization)
            .environment(gradeNotifications)
            .preferredColorScheme(customization.colorScheme)
            .task { if scenePhase == .active { await store.start() } }
            .task(id: gradeNotifications.enabled && scenePhase == .active && store.access == .signedIn) {
                guard gradeNotifications.enabled, scenePhase == .active, store.access == .signedIn else { return }
                await gradeNotifications.refreshPermission()
                while !Task.isCancelled {
                    await store.checkForGradedAssignments()
                    do { try await Task.sleep(for: .seconds(120)) }
                    catch { return }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    store.enterBackground()
                    if store.access == .signedIn { gradeNotifications.scheduleRefresh() }
                }
                if phase == .active { Task { await store.enterForeground(); await store.start() } }
            }
        }
        .backgroundTask(.appRefresh(GradeNotifications.refreshID)) {
            await gradeNotifications.scheduleRefresh()
            await store.checkForGradedAssignments()
        }
    }

    /// Sign-in and the workspace share one appearance: the reader's chosen
    /// Light, Dark, or System, so the credential screens follow the device too.
}

enum WorkspaceTab: Hashable {
    case grades, schedule, inbox, records, account
}

/// The Account tab opens Settings by value as well, so the tab's whole path is
/// one stack: Settings' own screens are pushed onto the same path.
enum AccountRoute: Hashable {
    case settings
}

struct WorkspaceView: View {
    @Environment(AppStore.self) private var store
    @Environment(CustomizationStore.self) private var customization
    @State private var selectedTab: WorkspaceTab = .grades
    var body: some View {
        Group {
            if #available(iOS 18.0, *) {
                ModernTabs(selectedTab: $selectedTab)
            } else {
                LegacyTabs(selectedTab: $selectedTab)
            }
        }
        .task { await store.preloadWorkspace() }
        .tint(customization.accentColor)
        .environment(\.schoolityPrimaryAction, customization.primaryAction)
        .modifier(SchoolityTabBarBackground())
    }
}

@available(iOS 18.0, *)
private struct ModernTabs: View {
    @Binding var selectedTab: WorkspaceTab

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Grades", systemImage: "chart.bar", value: WorkspaceTab.grades) {
                NavigationStack { GradebookView() }
            }
            Tab("Schedule", systemImage: "calendar", value: WorkspaceTab.schedule) {
                NavigationStack { ScheduleView() }
            }
            Tab("Inbox", systemImage: "tray", value: WorkspaceTab.inbox) {
                NavigationStack { ResourceView(resource: .mail) }
            }
            Tab("Records", systemImage: "list.bullet.rectangle", value: WorkspaceTab.records) {
                NavigationStack { RecordsView() }
            }
            Tab("Account", systemImage: "person.crop.circle", value: WorkspaceTab.account) {
                NavigationStack { AccountDetailsView() }
            }
        }
    }
}

private struct LegacyTabs: View {
    @Binding var selectedTab: WorkspaceTab

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack { GradebookView() }
                .tabItem { Label("Grades", systemImage: "chart.bar") }
                .tag(WorkspaceTab.grades)
            NavigationStack { ScheduleView() }
                .tabItem { Label("Schedule", systemImage: "calendar") }
                .tag(WorkspaceTab.schedule)
            NavigationStack { ResourceView(resource: .mail) }
                .tabItem { Label("Inbox", systemImage: "tray") }
                .tag(WorkspaceTab.inbox)
            NavigationStack { RecordsView() }
                .tabItem { Label("Records", systemImage: "list.bullet.rectangle") }
                .tag(WorkspaceTab.records)
            NavigationStack { AccountDetailsView() }
                .tabItem { Label("Account", systemImage: "person.crop.circle") }
                .tag(WorkspaceTab.account)
        }
    }
}

/// iOS 26 gives the tab bar its own system material, as the navigation bar gets
/// in `schoolityNavigationChrome()`. Older releases keep the app's panel.
private struct SchoolityTabBarBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
        } else {
            content
                .toolbarBackground(SchoolityPalette.panel, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
        }
    }
}

struct AccountDetailsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            Section {
                if let profile = store.profile {
                    profileRow(profile)
                } else if store.isLoadingProfile {
                    profileSkeleton
                }
            }

            Section("Student ID") {
                StudentIDSection()
            }

            Section {
                NavigationLink(value: AccountRoute.settings) {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                Button(role: .destructive) {
                    Task { await store.signOut() }
                } label: {
                    Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } footer: {
                Text(appVersion)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
        }
        .schoolityList()
        .task { await store.loadProfile(refresh: store.profile?.studentId == nil) }
        .refreshable { await store.loadProfile(refresh: true) }
        .navigationTitle("Account")
        .schoolityNavigationChrome()
        .navigationDestination(for: AccountRoute.self) { route in
            switch route {
            case .settings: CustomizationView()
            }
        }
    }

    private func profileRow(_ profile: StudentProfile) -> some View {
        HStack(spacing: 14) {
            IconTile(symbol: "person.fill", size: 52, background: .soft)
            VStack(alignment: .leading, spacing: 3) {
                Text(profile.name)
                    .font(.system(.title3, weight: .semibold))
                    .foregroundStyle(SchoolityPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(schoolName)
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
                if !profile.grade.isEmpty {
                    Text("Grade \(profile.grade)")
                        .font(SchoolityText.caption)
                        .foregroundStyle(SchoolityPalette.faint)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }

    private var profileSkeleton: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(SchoolityPalette.soft)
                .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 9) {
                SkeletonBlock(width: 170, height: 16)
                SkeletonBlock(width: 130, height: 12)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .accessibilityHidden(true)
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "Version \(version) (\(build))"
    }

    private var schoolName: String {
        if let school = store.profile?.school,
           !school.isEmpty,
           school != "Your school" {
            return school
        }
        for section in store.studentInfo?.sections ?? [] {
            if let school = section.fields.first(where: {
                $0.label.localizedCaseInsensitiveContains("school") && !$0.value.isEmpty
            })?.value {
                return school
            }
        }
        if let school = store.courseHistory?.courses.first(where: { !$0.school.isEmpty })?.school {
            return school
        }
        return store.profile?.school ?? "Your school"
    }
}
