import SwiftUI

/// Shows or hides variable-height content without resizing the row over time.
struct SchoolityReveal<Content: View>: View {
    let isExpanded: Bool
    let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false

    init(isExpanded: Bool, @ViewBuilder content: () -> Content) {
        self.isExpanded = isExpanded
        self.content = content()
    }

    var body: some View {
        if isExpanded {
            content
                .opacity(visible ? 1 : 0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: visible)
                .onAppear { visible = true }
                .onDisappear { visible = false }
        }
    }
}
