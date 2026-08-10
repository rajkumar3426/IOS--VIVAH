import SwiftUI

/// Read-only view shown when the user taps an already-completed task card.
/// Mirrors Android `CompletedTaskSheetContent`.
struct CompletedTaskSheet: View {
    let taskData: TaskData

    @State private var showProofPreview: Bool = false



    /// Resolves a possibly-relative proof path against the API host. Mapped
    /// proofs already arrive absolute; this covers anything that still comes
    /// through as a stored server path.
    private var proofUrl: String? {
        guard let raw = taskData.lastProof, !raw.isEmpty else { return nil }
        if raw.hasPrefix("http://") || raw.hasPrefix("https://") ||
            raw.hasPrefix("file://") || raw.hasPrefix("content://") {
            return raw
        }
        return team4MediaUrl(raw) ?? raw
    }

    /* The habit was accepted either way — what differs is whether it scored.
       Calling a 0-point submission "Not Approved" read as a rejection, which it
       is not: a late wake-up is recorded, it just pays nothing. */
    private var scored: Bool { taskData.earnedPoints > 0 }

    private var statusText: String {
        scored ? "Completed · +\(taskData.earnedPoints) points" : "Submitted · 0 points"
    }

    private var statusColor: Color {
        scored
            ? .successGreen
            : Color(red: 0xF5 / 255.0, green: 0x7C / 255.0, blue: 0x00 / 255.0)
    }

    /// Daily Learning banks an audio or an image under one card, so the card's
    /// own proofType cannot say which of them actually arrived — the stored
    /// file's extension can.
    private var previewType: String {
        guard let url = proofUrl?.split(separator: "?").first?.lowercased() else {
            return taskData.proofType
        }
        if [".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp", ".heic"].contains(where: url.hasSuffix) {
            return "Photos"
        }
        if [".mp4", ".mov", ".webm", ".mkv", ".3gp"].contains(where: url.hasSuffix) {
            return "Videos"
        }
        if [".mp3", ".m4a", ".wav", ".ogg", ".aac"].contains(where: url.hasSuffix) {
            return "Audios"
        }
        return taskData.proofType
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Task animation framed in a soft brand-tinted container to
                // match the task-detail sheet for a consistent look.
                HabitArtwork(title: taskData.title)

                Spacer().frame(height: 20)

                Text(taskData.title)
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(.darkBlue)
                    .multilineTextAlignment(.center)

                Spacer().frame(height: 8)

                Text("Completed")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.successGreen)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(
                        Capsule().fill(Color.successGreen.opacity(0.12))
                    )

                Spacer().frame(height: 24)

                // Stat row: points + status
                HStack(spacing: 12) {
                    statCard(
                        icon: "star.fill",
                        iconColor: .primaryBlue,
                        background: Color.primaryBlue.opacity(0.07),
                        value: "+\(taskData.earnedPoints)",
                        label: "Points Earned"
                    )
                    statCard(
                        icon: "checkmark.circle.fill",
                        iconColor: statusColor,
                        background: statusColor.opacity(0.10),
                        value: statusText,
                        label: "Status"
                    )
                }

                if let displayAnswer = bestAnswer {
                    Spacer().frame(height: 20)
                    answerBlock(displayAnswer)
                }

                if let proofUrl = proofUrl {
                    Spacer().frame(height: 20)
                    proofBlock(url: proofUrl)
                }

                Spacer().frame(height: 24)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .measuringSheetContentHeight()
        }
        .fittedSheet()
        .fullScreenCover(isPresented: $showProofPreview) {
            if let proofUrl = proofUrl {
                MediaPreviewDialog(
                    urlString: proofUrl,
                    proofType: previewType,
                    onDismiss: { showProofPreview = false }
                )
            }
        }
    }

    private var bestAnswer: String? {
        if let v = taskData.submittedValue, !v.isEmpty, v != "null" { return v }
        if let v = taskData.inputValue,     !v.isEmpty, v != "null" { return v }
        return nil
    }

    @ViewBuilder
    private func statCard(
        icon: String,
        iconColor: Color,
        background: Color,
        value: String,
        label: String
    ) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .resizable().scaledToFit()
                .frame(width: 24, height: 24)
                .foregroundColor(iconColor)
            Text(value)
                .font(.system(size: 20, weight: .heavy))
                .foregroundColor(.darkBlue)
                .multilineTextAlignment(.center)
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(background))
    }

    @ViewBuilder
    private func answerBlock(_ answer: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("YOUR ANSWER")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.gray)
                .padding(.leading, 4)
            Text(answer)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.darkBlue)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.primaryBlue.opacity(0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.primaryBlue.opacity(0.2), lineWidth: 1)
                )
        }
    }

    @ViewBuilder
    private func proofBlock(url: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("YOUR PROOF")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.gray)
                .padding(.leading, 4)

            let kind = ProofMediaKind.classify(proofType: previewType, urlString: url)

            Button {
                showProofPreview = true
            } label: {
                Group {
                    switch kind {
                    case .image:
                        imagePreviewTile(url: url)
                    case .video, .other:
                        otherPreviewTile()
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private func imagePreviewTile(url: String) -> some View {
        ZStack(alignment: .topTrailing) {
            AsyncImage(url: URL(string: url)) { phase in
                switch phase {
                case .empty:
                    ZStack {
                        Color.gray.opacity(0.1)
                        ProgressView()
                    }
                case .success(let img):
                    img.resizable().scaledToFill()
                case .failure:
                    Color.gray.opacity(0.15)
                @unknown default:
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(1.6, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 16))

            ZStack {
                Circle().fill(Color.black.opacity(0.55))
                Image(systemName: "eye.fill")
                    .resizable().scaledToFit()
                    .frame(width: 16, height: 16)
                    .foregroundColor(.white)
            }
            .frame(width: 36, height: 36)
            .padding(10)
        }
    }

    @ViewBuilder
    private func otherPreviewTile() -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.primaryBlue.opacity(0.1))
                Image(systemName: iconForProofType())
                    .resizable().scaledToFit()
                    .frame(width: 22, height: 22)
                    .foregroundColor(.primaryBlue)
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 2) {
                Text(previewType.capitalized)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.darkBlue)
                Text("Tap to preview")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }
            Spacer()
            Image(systemName: "eye.fill")
                .foregroundColor(.primaryBlue)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.gray.opacity(0.05))
        )
    }

    private func iconForProofType() -> String {
        let p = previewType.uppercased()
        if p.contains("DOCUMENT") { return "list.bullet.rectangle" }
        if p.contains("AUDIO") || p.contains("VOICE") { return "waveform" }
        if p.contains("VIDEO") { return "video.fill" }
        return "bell.fill"
    }
}
