import SwiftUI

/// Native grouped settings list: inset group cards on the system canvas.
struct SchoolityListStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .listStyle(.insetGrouped)
            .listSectionSpacing(16)
            .scrollContentBackground(.hidden)
            .background { SchoolityBackdrop() }
            .environment(\.defaultMinListRowHeight, 48)
    }
}

/// The signed-in pages: one flat column of panels, like the workspace.
struct SchoolityPageListStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .listStyle(.plain)
            .listSectionSpacing(0)
            .scrollContentBackground(.hidden)
            .background { SchoolityBackdrop() }
            .environment(\.defaultMinListRowHeight, 1)
    }
}

extension View {
    func schoolityList() -> some View { modifier(SchoolityListStyle()) }
    func schoolityPageList() -> some View { modifier(SchoolityPageListStyle()) }

    /// Use the native navigation bar so newer iOS releases can provide their
    /// system material while older releases keep the app's canvas treatment.
    func schoolityNavigationChrome() -> some View {
        self
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
            .modifier(SchoolityNavigationBarBackground())
    }

    /// A flat panel card, the website's only surface level.
    func schoolityCard(padding: CGFloat = SchoolitySpace.s3, radius: CGFloat = SchoolityRadius.card) -> some View {
        modifier(SchoolityCardSurface(padding: padding, radius: radius))
    }

    /// A small label or control that floats on the app's own surface: Liquid
    /// Glass on iOS 26, a material before it. Padding belongs inside the shape.
    @ViewBuilder
    func schoolityGlassChip() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: Capsule())
        } else {
            self.background(.regularMaterial, in: Capsule())
        }
    }

    /// A surface that floats above the content it covers. iOS 26 draws it as
    /// Liquid Glass; earlier releases keep the app's panel.
    @ViewBuilder
    func schoolityFloatingPanel(padding: CGFloat = SchoolitySpace.s4,
                                radius: CGFloat = SchoolityRadius.large) -> some View {
        if #available(iOS 26.0, *) {
            self
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            self.schoolityCard(padding: padding, radius: radius)
        }
    }

    /// A full-bleed card row inside a plain `List`.
    func schoolityPageRow(top: CGFloat = 0, bottom: CGFloat = SchoolitySpace.s2, horizontal: CGFloat = SchoolitySpace.s4) -> some View {
        listRowInsets(EdgeInsets(top: top, leading: horizontal, bottom: bottom, trailing: horizontal))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    /// A card with the page's equal gutters already applied.
    func schoolityCardRow(top: CGFloat = 0, bottom: CGFloat = SchoolitySpace.s2, padding: CGFloat = SchoolitySpace.s3) -> some View {
        schoolityCard(padding: padding)
            .schoolityPageRow(top: top, bottom: bottom)
    }
}

private struct SchoolityNavigationBarBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.toolbarBackground(.automatic, for: .navigationBar)
        } else {
            content
                .toolbarBackground(SchoolityPalette.canvas, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
        }
    }
}
