import SwiftUI

struct ScoreEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var assignment: Assignment
    let categories: [String]
    let save: (Assignment) -> Void
    @State private var earned = ""
    @State private var possible = ""

    private var earnedValue: Double? { Double(earned.replacing(",", with: ".")) }
    private var possibleValue: Double? { Double(possible.replacing(",", with: ".")) }
    private var possibleIsValid: Bool {
        if possible.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        return possibleValue?.isFinite == true && (possibleValue ?? -1) >= 0
    }
    private var valid: Bool {
        !assignment.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        earnedValue?.isFinite == true && (earnedValue ?? -1) >= 0 &&
        possibleIsValid
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Assignment title", text: $assignment.title)
                    Picker("Category", selection: $assignment.category) {
                        ForEach(categories, id: \.self) { Text($0).tag($0) }
                    }
                } footer: {
                    Text("A hypothetical assignment stays on this iPhone. Your school record is not changed.")
                }
                Section {
                    TextField("Points earned", text: $earned).keyboardType(.decimalPad)
                    TextField("Points possible", text: $possible).keyboardType(.decimalPad)
                } header: {
                    Text("Hypothetical score")
                } footer: {
                    if let earnedValue, let possibleValue,
                       possibleValue > 0, earnedValue > possibleValue {
                        Text("More points than the assignment is worth. The estimate shows the result.")
                    } else {
                        Text("Schoolity recalculates the course estimate from these points. The district's score stays as it is.")
                    }
                }
            }
            .navigationTitle("Hypothetical score")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        assignment.earned = earnedValue
                        assignment.possible = possibleValue ?? 0
                        assignment.hypothetical = true
                        save(assignment)
                        dismiss()
                    }.disabled(!valid)
                }
            }
            .onAppear {
                earned = assignment.earned.map(GradeMath.input) ?? ""
                possible = assignment.possible > 0 ? GradeMath.input(assignment.possible) : ""
            }
        }
    }
}
