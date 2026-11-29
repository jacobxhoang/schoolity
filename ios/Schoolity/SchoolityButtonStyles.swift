import SwiftUI

/// The filled primary action. The tint decides both halves: the fill is the
/// reader's accent (the ink by default) and the label is whichever of white or
/// black reads on it, so a light fill never gets a light label.
struct SchoolityPrimaryAction: Equatable {
    var fill: Color
    var label: Color

    static let ink = SchoolityPrimaryAction(fill: SchoolityPalette.ink, label: SchoolityPalette.onInk)
}

private struct SchoolityPrimaryActionKey: EnvironmentKey {
    static let defaultValue = SchoolityPrimaryAction.ink
}

extension EnvironmentValues {
    var schoolityPrimaryAction: SchoolityPrimaryAction {
        get { self[SchoolityPrimaryActionKey.self] }
        set { self[SchoolityPrimaryActionKey.self] = newValue }
    }
}

/// A prominent action is one filled capsule. The system's tinted glass painted
/// its fill and its label with the same tint, so the ink accent put a white
/// label on a white fill in Dark Mode; this draws both from `SchoolityPrimaryAction`.
struct SchoolityPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Content(configuration: configuration)
    }

    private struct Content: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.schoolityPrimaryAction) private var action

        var body: some View {
            let shape = Capsule()
            configuration.label
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(action.label)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .frame(minHeight: 52)
                .background(action.fill, in: shape)
                .opacity(isEnabled ? (configuration.isPressed ? 0.82 : 1) : 0.45)
                .animation(SchoolityMotion.calm(.easeOut(duration: 0.12), reduceMotion: reduceMotion),
                           value: configuration.isPressed)
                .contentShape(shape)
        }
    }
}

/// A quieter action beside a primary one, drawn by the system style.
struct SchoolitySecondaryButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: PrimitiveButtonStyleConfiguration) -> some View {
        Content(configuration: configuration)
    }

    private struct Content: View {
        let configuration: PrimitiveButtonStyleConfiguration

        var body: some View {
            Group {
                if #available(iOS 26.0, *) {
                    Button(action: configuration.trigger) { configuration.label }
                        .buttonStyle(.glass)
                } else {
                    Button(action: configuration.trigger) { configuration.label }
                        .buttonStyle(.bordered)
                }
            }
            .font(.subheadline.weight(.medium))
            .controlSize(.large)
        }
    }
}

/// A pressed state for whole-card links, without moving text at accessibility sizes.
struct SchoolityCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Content(configuration: configuration)
    }

    private struct Content: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.995 : 1)
                .opacity(configuration.isPressed ? 0.9 : 1)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
        }
    }
}
