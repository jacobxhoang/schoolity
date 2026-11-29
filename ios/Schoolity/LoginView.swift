import SwiftUI

/// Saved sign-in and school credentials, on the same system surfaces as the
/// workspace. Both screens follow the reader's Light, Dark, or System choice,
/// and their cards are Liquid Glass on iOS 26.
struct SavedSignInView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ZStack {
                LoginBackdrop()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        LoginTopBar()

                        if typeSize.isAccessibilitySize {
                            Text("Saved sign-in")
                                .font(SchoolityText.sectionTitle)
                                .foregroundStyle(SchoolityPalette.ink)
                                .accessibilityAddTraits(.isHeader)
                        } else {
                            LoginIntro(
                                eyebrow: "Saved sign-in",
                                title: "Welcome back.",
                                deck: "Your school sign-in is saved on this iPhone and protected by \(store.unlockMethod)."
                            )
                        }

                        LoginPanel {
                            VStack(alignment: .leading, spacing: 16) {
                                HStack(alignment: .center, spacing: 14) {
                                    LoginBadge(symbol: store.unlockSymbol)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("Sign in with \(store.unlockMethod)")
                                            .font(SchoolityText.cardTitle)
                                            .foregroundStyle(SchoolityPalette.ink)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Text("No password needed. Your saved credentials stay in the protected Keychain.")
                                            .font(SchoolityText.meta)
                                            .foregroundStyle(SchoolityPalette.muted)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                }

                                if let error = store.unlockError {
                                    LoginNotice(message: error)
                                }
                            }
                        }

                        VStack(spacing: 10) {
                            Button {
                                Task { await store.unlockSavedSignIn() }
                            } label: {
                                HStack(spacing: 8) {
                                    Spacer(minLength: 0)
                                    if store.isUnlocking {
                                        ProgressView()
                                            .tint(SchoolityPalette.onInk)
                                    }
                                    Text("Sign in")
                                    Spacer(minLength: 0)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(SchoolityPrimaryButtonStyle())
                            .disabled(store.isUnlocking)
                            .accessibilityIdentifier("login.unlock")
                            .accessibilityLabel("Sign in")
                            .accessibilityHint("Use saved sign-in with \(store.unlockMethod)")

                            Button("Sign in again") { store.usePasswordInstead() }
                                .buttonStyle(SchoolitySecondaryButtonStyle())
                                .frame(maxWidth: .infinity)
                                .accessibilityIdentifier("login.usePassword")
                        }

                        if !typeSize.isAccessibilitySize {
                            Text("Cancel leaves your saved sign-in for another try.")
                                .font(SchoolityText.caption)
                                .foregroundStyle(SchoolityPalette.faint)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: 560, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 20)
                    .padding(.top, 22)
                    .padding(.bottom, 32)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .toolbar(.hidden, for: .navigationBar)
            .tint(SchoolityPalette.ink)
        }
    }
}

struct LoginView: View {
    @Environment(AppStore.self) private var store
    @State private var username = ""
    @State private var password = ""
    @State private var reveal = false
    @FocusState private var focus: Field?

    private enum Field { case username, password }

    var body: some View {
        NavigationStack {
            ZStack {
                LoginBackdrop()
                GeometryReader { proxy in
                    ScrollView {
                        loginContent(compact: proxy.size.height < 700)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .tint(SchoolityPalette.ink)
        }
    }

    private func loginContent(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 14 : 20) {
            LoginTopBar()

            VStack(alignment: .leading, spacing: 8) {
                Text("The Anoka-Hennepin student dashboard.")
                    .font(.system(compact ? .title2 : .largeTitle, weight: .semibold))
                    .tracking(compact ? -0.6 : -1.2)
                    .foregroundStyle(SchoolityPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                Text("Sign in with your StudentVUE account.")
                    .font(SchoolityText.body)
                    .foregroundStyle(SchoolityPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            LoginPanel(padding: compact ? 16 : 20) {
                VStack(alignment: .leading, spacing: compact ? 12 : 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        LoginFieldLabel(text: "Username")
                        TextField(
                            "Username",
                            text: $username,
                            prompt: Text("StudentVUE username").foregroundStyle(SchoolityPalette.faint)
                        )
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .focused($focus, equals: .username)
                        .onSubmit { focus = .password }
                        .accessibilityIdentifier("login.username")
                        .modifier(LoginFieldShell())
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        LoginFieldLabel(text: "Password")
                        HStack(spacing: 6) {
                            Group {
                                if reveal {
                                    TextField(
                                        "Password",
                                        text: $password,
                                        prompt: Text("School password").foregroundStyle(SchoolityPalette.faint)
                                    )
                                } else {
                                    SecureField(
                                        "Password",
                                        text: $password,
                                        prompt: Text("School password").foregroundStyle(SchoolityPalette.faint)
                                    )
                                }
                            }
                            .textContentType(.password)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($focus, equals: .password)
                            .submitLabel(.go)
                            .onSubmit(signIn)
                            .accessibilityIdentifier("login.password")
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Button {
                                reveal.toggle()
                            } label: {
                                Text(reveal ? "Hide" : "Show")
                                    .font(SchoolityText.meta.weight(.semibold))
                                    .foregroundStyle(SchoolityPalette.ink)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(reveal ? "Hide password" : "Show password")
                        }
                        .modifier(LoginFieldShell())
                    }

                    if let error = store.loginError {
                        LoginNotice(message: error)
                    }
                }
            }

            Button(action: signIn) {
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    if store.isLoading || store.signingOut {
                        ProgressView()
                            .tint(SchoolityPalette.onInk)
                    }
                    Text(store.isLoading || store.signingOut ? "Signing in…" : "Sign in")
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(SchoolityPrimaryButtonStyle())
            .disabled(
                username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                password.isEmpty ||
                store.isLoading ||
                store.signingOut
            )
            .accessibilityIdentifier("login.submit")

            Text("Schoolity is an independent student project, not affiliated with Anoka-Hennepin Schools or Edupoint.")
                .font(SchoolityText.caption)
                .foregroundStyle(SchoolityPalette.faint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 560, alignment: .leading)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
        .padding(.top, compact ? 14 : 20)
        .padding(.bottom, 32)
    }

    private func signIn() {
        guard !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !password.isEmpty, !store.isLoading, !store.signingOut else { return }
        focus = nil
        let submitted = password
        password = ""
        Task { await store.signIn(username: username, password: submitted) }
    }
}

// MARK: - Sign-in pieces

private struct LoginBackdrop: View {
    var body: some View {
        SchoolityPalette.canvas.ignoresSafeArea()
    }
}

private struct LoginTopBar: View {
    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Text("S")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(SchoolityPalette.onInk)
                    .frame(width: 32, height: 32)
                    .background(SchoolityPalette.ink, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .accessibilityHidden(true)
                Text("Schoolity")
                    .font(SchoolityText.cardTitle)
                    .tracking(-0.8)
                    .foregroundStyle(SchoolityPalette.ink)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Schoolity")

            Spacer(minLength: 8)

            NavigationLink {
                PrivacyView()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "hand.raised.fill")
                        .font(.system(size: 12, weight: .medium))
                    Text("Privacy")
                }
                .font(SchoolityText.meta.weight(.medium))
                .foregroundStyle(SchoolityPalette.muted)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .contentShape(Capsule())
                .schoolityGlassChip()
            }
            .buttonStyle(.plain)
        }
    }
}

private struct LoginIntro: View {
    let eyebrow: String
    let title: String
    let deck: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Circle()
                    .fill(SchoolityPalette.ink)
                    .frame(width: 5, height: 5)
                    .accessibilityHidden(true)
                Text(eyebrow.uppercased())
                    .font(SchoolityText.caption.weight(.medium))
                    .tracking(0.8)
                    .foregroundStyle(SchoolityPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .schoolityGlassChip()
            .accessibilityElement(children: .combine)

            Text(title)
                .font(.system(.largeTitle, weight: .semibold))
                .tracking(-1.2)
                .foregroundStyle(SchoolityPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if !deck.isEmpty {
                Text(deck)
                    .font(SchoolityText.body)
                    .foregroundStyle(SchoolityPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The credential card: Liquid Glass on iOS 26, a material before it, so the
/// card stays translucent over the canvas in either appearance.
private struct LoginPanel<Content: View>: View {
    let padding: CGFloat
    let content: () -> Content

    init(padding: CGFloat = 20, @ViewBuilder content: @escaping () -> Content) {
        self.padding = padding
        self.content = content
    }

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(LoginPanelSurface())
    }
}

private struct LoginPanelSurface: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: SchoolityRadius.large, style: .continuous)
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content
                .background(.regularMaterial, in: shape)
                .overlay {
                    shape.strokeBorder(SchoolityPalette.line, lineWidth: 0.5)
                }
        }
    }
}

private struct LoginBadge: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 22, weight: .medium))
            .foregroundStyle(SchoolityPalette.ink)
            .frame(width: 48, height: 48)
            .background(SchoolityPalette.field, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
    }
}

private struct LoginFieldLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(SchoolityText.meta.weight(.medium))
            .foregroundStyle(SchoolityPalette.muted)
    }
}

private struct LoginFieldShell: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.subheadline)
            .foregroundStyle(SchoolityPalette.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 50)
            .background(SchoolityPalette.field, in: RoundedRectangle(cornerRadius: SchoolityRadius.panel, style: .continuous))
    }
}

private struct LoginNotice: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(SchoolityPalette.muted)
                .accessibilityHidden(true)
            Text(message)
                .font(SchoolityText.meta)
                .foregroundStyle(SchoolityPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SchoolityPalette.field, in: RoundedRectangle(cornerRadius: SchoolityRadius.panel, style: .continuous))
        .accessibilityAddTraits(.updatesFrequently)
    }
}
