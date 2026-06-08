import SwiftUI
import AVKit

/// Full-screen preview dialog for a previously-submitted proof.
/// Images render inline. Video shows an inline player. Other types fall back
/// to a "Open externally" link.
struct MediaPreviewDialog: View {
    let urlString: String
    let proofType: String
    var onDismiss: () -> Void

    private var url: URL? { URL(string: urlString) }

    private var classification: ProofMediaKind {
        ProofMediaKind.classify(proofType: proofType, urlString: urlString)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack {
                HStack {
                    Spacer()
                    Button(action: onDismiss) {
                        Image(systemName: "xmark.circle.fill")
                            .resizable()
                            .frame(width: 34, height: 34)
                            .foregroundColor(.white.opacity(0.95))
                            .shadow(radius: 4)
                    }
                    .padding(.top, 16)
                    .padding(.trailing, 16)
                }
                Spacer()
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let url = url {
            switch classification {
            case .image:
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .empty:
                        ProgressView().tint(.white)
                    case .success(let img):
                        img.resizable().scaledToFit()
                    case .failure:
                        externalFallback(url: url, label: "Cannot load image")
                    @unknown default:
                        EmptyView()
                    }
                }
            case .video:
                VideoPlayer(player: AVPlayer(url: url))
                    .ignoresSafeArea()
            case .other:
                externalFallback(url: url, label: "Cannot preview this file in app")
            }
        } else {
            Text("Invalid URL").foregroundColor(.white)
        }
    }

    @ViewBuilder
    private func externalFallback(url: URL, label: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.text.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 70, height: 70)
                .foregroundColor(.white)
            Text(label)
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            Link("Open externally", destination: url)
                .foregroundColor(.cyan)
                .font(.system(size: 16, weight: .semibold))
        }
        .padding(40)
    }
}

enum ProofMediaKind {
    case image, video, other

    static func classify(proofType: String, urlString: String) -> ProofMediaKind {
        let p = proofType.uppercased()
        let u = urlString.lowercased()

        let imageExts = [".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp", ".heic"]
        let videoExts = [".mp4", ".mov", ".webm", ".mkv", ".3gp"]
        let audioExts = [".mp3", ".m4a", ".wav", ".ogg", ".aac"]
        let docExts   = [".pdf", ".doc", ".docx", ".xls", ".xlsx", ".ppt", ".pptx", ".txt"]

        let looksImage = imageExts.contains(where: u.contains)
        let looksVideo = videoExts.contains(where: u.contains)
        let looksAudio = audioExts.contains(where: u.contains)
        let looksDoc   = docExts.contains(where: u.contains)

        if p == "PHOTO" || p == "PHOTOS" || looksImage { return .image }
        if p == "VIDEO" || p == "VIDEOS" || looksVideo { return .video }
        if looksAudio || looksDoc { return .other }
        if !["VIDEO", "VIDEOS", "AUDIO", "AUDIOS", "VOICE", "DOCUMENT", "DOCUMENTS"].contains(p) {
            return .image
        }
        return .other
    }
}
