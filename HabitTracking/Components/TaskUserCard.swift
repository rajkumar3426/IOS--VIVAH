import SwiftUI

struct TaskUserCard: View {
    let taskData: TaskData
    let onTap: () -> Void

    @State private var pulse: Bool = false

    private var isDone: Bool { taskData.taskStatus == 0 }

    var body: some View {
        GeometryReader { geo in
            let cardW = geo.size.width
            let imageBox  = clamp(cardW * 0.46, min: 58, max: 96)
            let imageInner = clamp(cardW * 0.40, min: 50, max: 84)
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
                            .fill(Color.white.opacity(isDone ? 0.15 : 0.0))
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
                        if let inputValue = taskData.inputValue, !inputValue.isEmpty {
                            Text(inputValue)
                                .font(.system(size: badgeFont))
                                .foregroundColor(Color.white.opacity(0.80))
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .padding(.horizontal, 4)
                            Spacer().frame(height: 3)
                        } else {
                            Spacer().frame(height: 6)
                        }
                        Text("✓ Completed")
                            .font(.system(size: badgeFont, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(Color.white.opacity(0.22))
                            )
                    } else {
                        Text("\(taskData.currentProofCount)/\(taskData.requiredProofCount) Submitted")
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
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .shadow(color: Color.black.opacity(0.18), radius: isDone ? 10 : 8, x: 0, y: 4)
            .scaleEffect(pulse ? 1.03 : 1.0)
            .onAppear {
                guard !isDone else { return }
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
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

    private var assetName: String {
        let t = title.lowercased()
        switch true {
        case t.contains("wake"), t.contains("morning"), t.contains("alarm"): return "wake_up"
        case t.contains("math"), t.contains("solve"), t.contains("calculate"): return "math"
        case t.contains("run"),  t.contains("walk"),  t.contains("exercise"): return "run"
        case t.contains("read"), t.contains("book"),  t.contains("learn"):    return "read"
        case t.contains("social"), t.contains("share"):                       return "social"
        case t.contains("groom"),  t.contains("enhance"):                     return "grooming"
        case t.contains("to do"),  t.contains("todo"), t.contains("list"):    return "todo"
        case t.contains("screen"), t.contains("mobile"), t.contains("addict"):return "screen_time"
        case t.contains("week"),   t.contains("update"):                      return "weekly"
        case t.contains("meet"):                                              return "meeting"
        default:                                                              return "engage"
        }
    }

    var body: some View {
        if let frame = GIFImage.firstFrame(named: assetName) {
            Image(uiImage: frame)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            Image(assetName)
                .resizable()
                .aspectRatio(contentMode: .fill)
        }
    }
}
