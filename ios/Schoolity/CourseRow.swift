import SwiftUI

/// A course row: the main action of the gradebook, drawn as a native list row
/// so the row itself carries the platform's link affordance.
struct CourseRow: View {
    @Environment(CustomizationStore.self) private var customization
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var customizing = false
    let course: Course

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) {
                    identity
                    grade
                }
            } else {
                HStack(spacing: 14) {
                    IconTile(symbol: customization.symbol(for: course.name), size: 44, background: .soft)
                    identity
                    Spacer(minLength: 8)
                    grade
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .contextMenu { Button("Customize class", systemImage: "paintbrush") { customizing = true } }
        .sheet(isPresented: $customizing) { ClassAppearanceSheet(title: course.name) }
    }

    private var grade: some View {
        let score = GradeMath.calculate(course)
        // The district's letter is the grade StudentVUE reports; only a course
        // without one falls back to Schoolity's own thresholds.
        let letter = course.officialLetter ?? GradeMath.letter(score)
        return VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 5) {
            Text(GradeMath.percent(score))
                .font(SchoolityText.statSmall)
                .tracking(-0.5)
                .foregroundStyle(SchoolityPalette.ink)
                .contentTransition(.numericText(value: score ?? 0))
            Text(letter)
                .font(SchoolityText.caption.weight(.semibold))
                .foregroundStyle(customization.gradeColor(score))
                .padding(.horizontal, 7)
                .padding(.vertical, 1)
                .background(SchoolityPalette.field, in: Capsule())
                .contentTransition(.numericText())
        }
        .monospacedDigit()
        .animation(SchoolityMotion.calm(SchoolityMotion.value, reduceMotion: reduceMotion), value: score)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityLabel("\(GradeMath.percent(score)), \(letter), Schoolity estimate")
    }

    private var identity: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(customization.name(for: course.name))
                .font(SchoolityText.cardTitle)
                .foregroundStyle(SchoolityPalette.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            let details = [course.teacher, course.room.isEmpty ? "" : "Room \(course.room)"]
                .filter { !$0.isEmpty }
                .joined(separator: " · ")
            if !details.isEmpty {
                Text(details)
                    .font(SchoolityText.meta)
                    .foregroundStyle(SchoolityPalette.muted)
                    .multilineTextAlignment(.leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
