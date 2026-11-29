import SwiftUI
import CoreImage.CIFilterBuiltins

enum StudentIDBarcode {
    /// One context for every barcode, and the last image kept, because building
    /// a context per render stalled the screen each time it came back into view
    /// — including the pop back to Account from a Settings submenu.
    private static let context = CIContext()
    private static var cached: (value: String, width: Int, height: Int, image: CGImage)?

    static func image(for value: String, width: Int, height: Int) -> CGImage? {
        // Round the requested width down, so a layout pass a few points wider
        // still reuses the bars instead of rendering them again.
        let pixelWidth = max(0, width / 32 * 32)
        if let cached, cached.value == value, cached.width == pixelWidth, cached.height == height {
            return cached.image
        }
        // Encode the exact district value, never strip leading zeros or silently
        // replace characters. Code 128 supports printable ASCII student numbers.
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              value.utf8.count <= 64,
              value.unicodeScalars.allSatisfy({ (32...126).contains($0.value) }),
              let data = value.data(using: .ascii, allowLossyConversion: false) else { return nil }
        let filter = CIFilter.code128BarcodeGenerator()
        filter.message = data
        filter.quietSpace = 10
        filter.barcodeHeight = 32
        guard let output = filter.outputImage else { return nil }
        let extent = output.extent.integral
        let scaleX = Int(floor(CGFloat(pixelWidth) / extent.width))
        let scaleY = Int(floor(CGFloat(height) / extent.height))
        guard scaleX >= 1, scaleY >= 1 else { return nil }
        let opaque = output.composited(over: CIImage(color: .white).cropped(to: extent))
            .transformed(by: CGAffineTransform(scaleX: CGFloat(scaleX), y: CGFloat(scaleY)))
        guard let image = context.createCGImage(opaque, from: opaque.extent) else { return nil }
        cached = (value, pixelWidth, height, image)
        return image
    }
}

private struct ScannableStudentID: View {
    @Environment(\.displayScale) private var displayScale
    let identifier: String
    var body: some View {
        GeometryReader { geometry in
            if let image = StudentIDBarcode.image(for: identifier, width: Int(geometry.size.width * displayScale), height: Int(120 * displayScale)) {
                Image(decorative: image, scale: displayScale)
                    .interpolation(.none)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("Barcode unavailable").foregroundStyle(.black)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(height: 132)
        .accessibilityHidden(true)
    }
}

struct StudentIDSection: View {
    @Environment(AppStore.self) private var store
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let profile = store.profile, let identifier = profile.studentId, !identifier.isEmpty {
                VStack(spacing: 16) {
                    ScannableStudentID(identifier: identifier)
                    Text(identifier)
                        .font(.title2.monospaced())
                        .foregroundStyle(.black)
                        .multilineTextAlignment(.center)
                        .textSelection(.enabled)
                        .accessibilityLabel("Student ID, \(identifier)")
                        .accessibilityIdentifier("studentID.number")
                }
                .padding(16)
                .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("studentID.card")
            } else if store.isLoadingProfile {
                ProgressView("Loading student ID…").frame(maxWidth: .infinity, minHeight: 180)
            } else {
                ContentUnavailableView {
                    Label("Student ID unavailable", systemImage: "barcode")
                } description: {
                    Text(store.profileError ?? "Your district hasn’t provided a student ID.")
                        .foregroundStyle(Color.primary.opacity(0.65))
                } actions: {
                    Button("Try again") { Task { await store.loadProfile(refresh: true) } }
                        .buttonStyle(.bordered)
                }
            }
        }.frame(maxWidth: .infinity)
    }
}
