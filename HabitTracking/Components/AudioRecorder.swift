import SwiftUI
import AVFoundation
import Observation

/// Inline voice-recorder UI used inside `TaskSubmitSheet` for AUDIO proof type.
/// Calls `onSaved(URL)` once the user taps Stop and the file is written to
/// the temp dir as an `.m4a`. Tap Cancel to discard.
struct AudioRecorderView: View {
    var onSaved: (URL) -> Void
    var onCancel: () -> Void

    @State private var rec = AudioRecorderService()
    @State private var seconds: Int = 0
    @State private var timer: Timer?
    @State private var permissionDenied: Bool = false

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(rec.isRecording
                              ? Color.red.opacity(0.18)
                              : Color.primaryBlue.opacity(0.12))
                        .frame(width: 46, height: 46)
                    Image(systemName: rec.isRecording ? "waveform" : "mic.fill")
                        .resizable().scaledToFit().frame(width: 22, height: 22)
                        .foregroundColor(rec.isRecording ? .red : .primaryBlue)
                        .scaleEffect(rec.isRecording ? 1.10 : 1.0)
                        .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true),
                                   value: rec.isRecording)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(rec.isRecording ? "Recording…" : "Voice Proof")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(rec.isRecording ? .red : .darkBlue)
                    Text(timeText)
                        .font(.system(size: 12).monospacedDigit())
                        .foregroundColor(.gray)
                }

                Spacer()

                if rec.isRecording {
                    Button(action: stop) {
                        Label("Stop", systemImage: "stop.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Capsule().fill(Color.red))
                    }
                } else {
                    Button(action: start) {
                        Label("Record", systemImage: "record.circle")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Capsule().fill(Color.primaryBlue))
                    }
                    Button(action: onCancel) {
                        Text("Cancel")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.gray)
                    }
                }
            }

            if permissionDenied {
                Text("Microphone access denied. Enable it in Settings → Privacy → Microphone.")
                    .font(.system(size: 11))
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(rec.isRecording ? Color.red.opacity(0.05) : Color.primaryBlue.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(rec.isRecording ? Color.red.opacity(0.35) : Color.primaryBlue.opacity(0.25), lineWidth: 1)
        )
        .onDisappear {
            timer?.invalidate()
            rec.cancel()
        }
    }

    private var timeText: String {
        let m = seconds / 60
        let s = seconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    private func start() {
        rec.requestPermission { granted in
            if !granted {
                permissionDenied = true
                return
            }
            do {
                try rec.start()
                permissionDenied = false
                seconds = 0
                timer?.invalidate()
                timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
                    seconds += 1
                }
            } catch {
                debugLog("AudioRecorder start failed: \(error)")
            }
        }
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        if let url = rec.stop() {
            onSaved(url)
        }
    }
}

// MARK: - Service

@Observable
final class AudioRecorderService: NSObject, AVAudioRecorderDelegate {
    var isRecording: Bool = false

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var currentURL: URL?

    func requestPermission(_ completion: @escaping (Bool) -> Void) {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            completion(true)
        case .denied:
            completion(false)
        case .undetermined:
            AVAudioApplication.requestRecordPermission { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        @unknown default:
            completion(false)
        }
    }

    func start() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true, options: [])

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("capture-\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44_100.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
        ]
        let r = try AVAudioRecorder(url: url, settings: settings)
        r.delegate = self
        guard r.record() else {
            throw NSError(domain: "AudioRecorderService", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "Failed to start AVAudioRecorder"])
        }
        recorder = r
        currentURL = url
        isRecording = true
    }

    @discardableResult
    func stop() -> URL? {
        recorder?.stop()
        let url = currentURL
        recorder = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        return url
    }

    func cancel() {
        if let r = recorder, r.isRecording {
            r.stop()
        }
        if let url = currentURL {
            try? FileManager.default.removeItem(at: url)
        }
        recorder = nil
        currentURL = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }
}
