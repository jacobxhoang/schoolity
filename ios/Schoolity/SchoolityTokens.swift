import SwiftUI
import Foundation

/// Figures are written the way the district reports them: a period before the
/// decimals and a comma between thousands, whatever region the iPhone is set
/// to. Dates keep following the reader's region.
enum SchoolityNumber {
    static let locale = Locale(identifier: "en_US")
}

enum SchoolityRadius {
    static let chip: CGFloat = 8
    static let panel: CGFloat = 10
    static let card: CGFloat = 16
    static let large: CGFloat = 20
}

enum SchoolitySpace {
    static let s0: CGFloat = 4
    static let s1: CGFloat = 8
    static let s2: CGFloat = 12
    static let s3: CGFloat = 16
    static let s4: CGFloat = 20
    static let s5: CGFloat = 24
    static let s6: CGFloat = 28
    static let s7: CGFloat = 32
    static let s8: CGFloat = 36
    static let s9: CGFloat = 44
}

/// The website's type scale in the system face, so Dynamic Type still applies.
/// Every view reads a role here instead of naming a font locally: `sectionTitle`
/// for a screen section, `cardTitle` for the title inside a card, `body` for
/// reading text, `meta` for supporting text and `caption` for compact badges and
/// table headers.
enum SchoolityText {
    static let sectionTitle = Font.system(.title3, weight: .semibold)
    /// The small label above a group, at the size a grouped list uses for its
    /// own section headers.
    static let sectionHeader = Font.footnote.weight(.semibold)
    static let cardTitle = Font.headline
    static let body = Font.subheadline
    static let meta = Font.footnote
    static let caption = Font.caption
    /// Chevrons and other small glyphs that follow a label's size.
    static let icon = Font.caption2
    static let stat = Font.system(.title, weight: .semibold)
    static let statSmall = Font.system(.title3, weight: .semibold)
}

/// Shared motion tokens. Every spring tier is named for the moment it covers, and
/// Reduce Motion swaps each one for a short fade instead of removing the change.
enum SchoolityMotion {
    /// Frequent inline disclosures settle quickly without overshooting row height.
    static let disclosure = Animation.snappy(duration: 0.2, extraBounce: 0)
    /// Something arriving or opening.
    static let reveal = Animation.spring(duration: 0.4, bounce: 0.14)
    /// A number people read moving to its new value. Never overshoots, so it never
    /// shows a value that is not true.
    static let value = Animation.spring(duration: 0.35, bounce: 0)
    /// A shape or ring growing into a new proportion, with a little give at the end.
    static let shape = Animation.spring(duration: 0.45, bounce: 0.15)

    /// The same motion, or a plain fade when Reduce Motion is on.
    static func calm(_ animation: Animation, reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.15) : animation
    }
}
