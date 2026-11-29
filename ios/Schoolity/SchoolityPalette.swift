import SwiftUI
import UIKit

/// The signed-in workspace wears the system's own surfaces, so Light, Dark and
/// Increase Contrast follow iOS exactly as a built-in app does. Ink stays the
/// product's monochrome accent: it is the label color, so a filled action is
/// black in Light Mode and near-white in Dark Mode without a value of its own.
enum SchoolityPalette {
    static let canvas = Color(uiColor: .systemGroupedBackground)
    static let panel = Color(uiColor: .secondarySystemGroupedBackground)
    static let ink = Color.primary
    static let muted = Color.secondary
    static let faint = Color(uiColor: .tertiaryLabel)
    static let line = Color(uiColor: .separator)
    static let lineStrong = Color(uiColor: .opaqueSeparator)
    static let field = Color(uiColor: .tertiarySystemFill)
    static let soft = Color(uiColor: .quaternarySystemFill)
    /// Text that sits on an ink-filled control: the page's own background, so it
    /// always contrasts with the label color the control is filled with.
    static let onInk = Color(uiColor: .systemBackground)
}

/// Action color. The app's own accent covers sheets and dialogs; the sign-in
/// screens replace it with the ink, and the workspace uses the reader's accent.
enum SchoolityStyle {
    static let accent = Color.accentColor
}
