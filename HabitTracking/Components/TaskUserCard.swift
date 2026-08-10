import SwiftUI

struct TaskUserCard: View {
    let taskData: TaskData
    let onTap: () -> Void

    private var isDone: Bool { taskData.taskStatus == 0 }

    var body: some View {
        GeometryReader { geo in
            let cardW = geo.size.width
            /* The card is square either way, but the completed variant stacks an
               extra row inside it — the points pill. Artwork at the pending size
               pushed that pill off the bottom edge, so the done state trades
               image for room. */
            let imageBox  = clamp(cardW * (isDone ? 0.36 : 0.46), min: 46, max: 96)
            let imageInner = clamp(cardW * (isDone ? 0.30 : 0.40), min: 38, max: 84)
            let pad       = clamp(cardW * 0.08, min: 8,  max: 16)
            let titleFont = clamp(cardW * 0.095, min: 13, max: 18)
            let subFont   = clamp(cardW * 0.072, min: 10, max: 13)
            let badgeFont = clamp(cardW * 0.065, min: 9,  max: 12)
            let badgeSize = clamp(cardW * 0.20,  min: 26, max: 38)
            let badgeIcon = clamp(cardW * 0.16,  min: 20, max: 30)

            ZStack {
                // Background gradient
                Group {
                    if isDone {
                        LinearGradient(
                            colors: [
                                Color(red: 0x1B / 255.0, green: 0x8E / 255.0, blue: 0x5A / 255.0),
                                .successGreen,
                                .darkBlue
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    } else {
                        LinearGradient(
                            colors: [.primaryBlue, .darkBlue],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                }

                // Decorative glow circles (completed only)
                if isDone {
                    Circle()
                        .fill(Color.white.opacity(0.08))
                        .frame(width: cardW * 0.55, height: cardW * 0.55)
                        .offset(x: -cardW * 0.28, y: -cardW * 0.28)
                    Circle()
                        .fill(Color.white.opacity(0.06))
                        .frame(width: cardW * 0.42, height: cardW * 0.42)
                        .offset(x: cardW * 0.28, y: cardW * 0.28)
                }

                // Center content
                VStack(spacing: 0) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.white.opacity(isDone ? 0.18 : 0.12))
                            .frame(width: imageBox, height: imageBox)
                        TaskIconImage(title: taskData.title)
                            .frame(width: imageInner, height: imageInner)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    Spacer().frame(height: 8)

                    Text(taskData.title)
                        .font(.system(size: titleFont, weight: .heavy))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .multilineTextAlignment(.center)

                    Spacer().frame(height: 4)

                    if isDone {
                        /* Points only. The typed answer used to sit here too and
                           pushed the points pill off the bottom of the square —
                           Walking showed "10000" and no score at all. It is on
                           the detail sheet, one tap away. */
                        Spacer().frame(height: 4)
                        Text(
                            // A habit can be submitted and still score nothing
                            // (a late wake-up, an off-target step count), so the
                            // badge reports the points rather than implying the
                            // task paid out.
                            taskData.earnedPoints > 0
                                ? "✓ +\(taskData.earnedPoints) pts"
                                : "✓ Submitted · 0 pts"
                        )
                        .font(.system(size: badgeFont, weight: .bold))
                        .foregroundColor(.white)
                        // Wrapping to a second line would push the pill off the
                        // card's bottom edge again.
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color.white.opacity(0.22))
                        )
                    } else {
                        Text(
                            taskData.progressLabel
                                ?? "\(taskData.currentProofCount)/\(taskData.requiredProofCount) Submitted"
                        )
                        .font(.system(size: subFont))
                        .foregroundColor(Color.white.opacity(0.85))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    }
                }
                .padding(pad)

                // Top-right "completed" badge
                if isDone {
                    VStack {
                        HStack {
                            Spacer()
                            ZStack {
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: badgeSize, height: badgeSize)
                                Image(systemName: "checkmark.circle.fill")
                                    .resizable()
                                    .frame(width: badgeIcon, height: badgeIcon)
                                    .foregroundColor(.successGreen)
                            }
                            .padding(8)
                        }
                        Spacer()
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .shadow(color: Color.black.opacity(0.18), radius: isDone ? 6 : 5, x: 0, y: 2)
            .contentShape(Rectangle())
            .onTapGesture { onTap() }
        }
        .aspectRatio(1.0, contentMode: .fit)
    }
}

private func clamp(_ v: CGFloat, min lo: CGFloat, max hi: CGFloat) -> CGFloat {
    Swift.min(Swift.max(v, lo), hi)
}

private struct TaskIconImage: View {
    let title: String

    /// Shares the sheets' mapping so a habit never shows one artwork on the card
    /// and a different one when opened.
    private var assetName: String { gifAsset(for: title.lowercased()) }

    var body: some View {
        if let frame = GIFImage.firstFrame(named: assetName) {
            Image(uiImage: frame)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            Image(assetName)
                .resizable()
                .aspectRatio(contentMode: .fit)
        }
    }
}
