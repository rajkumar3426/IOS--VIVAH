import SwiftUI

/// A habit's animation in its soft brand-tinted container, used at the top of
/// both task sheets.
///
/// The container takes the artwork's own shape rather than a fixed square. The
/// GIFs are authored at wildly different aspect ratios — wake_up is 889×500,
/// meeting 720×420, read 400×400, social 454×498 — and fitting a 1.8:1 frame
/// inside a square box fills barely half its height, leaving the animation as a
/// thin strip floating in the middle. Sizing the box from the artwork lets every
/// habit fill the same width and read at the same size.
struct HabitArtwork: View {
    let title: String
    /// Longest side of the container. The artwork sits inside it, inset by
    /// `inset` on every edge.
    var maxSide: CGFloat = 132
    var inset: CGFloat = 14

    private var assetName: String { gifAsset(for: title.lowercased()) }

    var body: some View {
        let ratio = GIFImage.aspectRatio(named: assetName)
        let longest = maxSide - inset * 2
        let artWidth  = ratio >= 1 ? longest : longest * ratio
        let artHeight = ratio >= 1 ? longest / ratio : longest
        let boxWidth  = artWidth + inset * 2
        let boxHeight = artHeight + inset * 2

        /* Corner radii scale with the box. A wide habit gets a box only 86pt
           tall, and the square layout's flat 28pt radius on that is nearly a
           lozenge — the corners bite into the artwork and read as a cut-off
           animation. */
        let boxRadius = min(28, min(boxWidth, boxHeight) * 0.24)
        let artRadius = max(6, boxRadius - 8)

        ZStack {
            LinearGradient(
                colors: [
                    Color.primaryBlue.opacity(0.10),
                    Color.darkBlue.opacity(0.06)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            GIFImage(name: assetName)
                .frame(width: artWidth, height: artHeight)
                .clipShape(RoundedRectangle(cornerRadius: artRadius))
        }
        .frame(width: boxWidth, height: boxHeight)
        .clipShape(RoundedRectangle(cornerRadius: boxRadius))
    }
}

#Preview {
    VStack(spacing: 16) {
        HabitArtwork(title: "Wake Up Early")
        HabitArtwork(title: "Daily Learning")
        HabitArtwork(title: "Public Speaking (Weekly)")
    }
}
