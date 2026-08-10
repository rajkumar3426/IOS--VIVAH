import SwiftUI
import UIKit
import UniformTypeIdentifiers
import AVFoundation
import PhotosUI

enum CaptureMediaType {
    case photo
    case video
}

/// SwiftUI wrapper that captures or picks a photo / video and returns a local
/// file URL via `onCapture`.
///
/// Dispatches at runtime:
/// - Camera available + photo/video → `UIImagePickerController` with `.camera`
/// - No camera + photo → `PHPickerViewController` (modern photo-library picker;
///   works reliably on iOS 17+ simulator, unlike the deprecated
///   `UIImagePickerController.photoLibrary` path)
/// - No camera + video → `PHPickerViewController` filtered to videos
struct CameraPicker: UIViewControllerRepresentable {
    let mediaType: CaptureMediaType
    var onCapture: (URL) -> Void
    var onCancel: () -> Void

    func makeUIViewController(context: Context) -> UIViewController {
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            return makeImagePicker(context: context)
        }
        return makePHPicker(context: context)
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    // MARK: - Camera path (UIImagePickerController)

    private func makeImagePicker(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.allowsEditing = false
        p.sourceType = .camera

        switch mediaType {
        case .photo:
            p.mediaTypes = [UTType.image.identifier]
            p.cameraCaptureMode = .photo
        case .video:
            p.mediaTypes = [UTType.movie.identifier]
            p.videoQuality = .typeMedium
            // Two seconds under the server's 60s ceiling on weekly_public, so a
            // clip recorded right up to the stop is never rejected on upload.
            p.videoMaximumDuration = TimeInterval(maxVideoSeconds)
            p.cameraCaptureMode = .video
        }
        p.delegate = context.coordinator
        return p
    }

    // MARK: - Library path (PHPickerViewController)

    private func makePHPicker(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.selectionLimit = 1
        config.filter = (mediaType == .photo) ? .images : .videos
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    final class Coordinator: NSObject,
                             UIImagePickerControllerDelegate,
                             UINavigationControllerDelegate,
                             PHPickerViewControllerDelegate {
        let parent: CameraPicker
        init(parent: CameraPicker) { self.parent = parent }

        // --- UIImagePickerController (camera) ---

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let url = info[.mediaURL] as? URL {
                parent.onCapture(url)
                return
            }
            if let img = info[.originalImage] as? UIImage,
               let data = img.jpegData(compressionQuality: 0.9) {
                let tmp = FileManager.default.temporaryDirectory
                    .appendingPathComponent("capture-\(UUID().uuidString).jpg")
                do {
                    try data.write(to: tmp)
                    parent.onCapture(tmp)
                    return
                } catch {
                    debugLog("CameraPicker: failed to write photo — \(error)")
                }
            }
            parent.onCancel()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onCancel()
        }

        // --- PHPickerViewController (photo library) ---

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            guard let result = results.first else {
                parent.onCancel()
                return
            }
            let provider = result.itemProvider

            if provider.canLoadObject(ofClass: UIImage.self) {
                provider.loadObject(ofClass: UIImage.self) { [weak self] obj, _ in
                    guard let self = self else { return }
                    if let img = obj as? UIImage,
                       let data = img.jpegData(compressionQuality: 0.9) {
                        let tmp = FileManager.default.temporaryDirectory
                            .appendingPathComponent("photo-\(UUID().uuidString).jpg")
                        do {
                            try data.write(to: tmp)
                            DispatchQueue.main.async { self.parent.onCapture(tmp) }
                            return
                        } catch {
                            debugLog("PHPicker: failed to write photo — \(error)")
                        }
                    }
                    DispatchQueue.main.async { self.parent.onCancel() }
                }
                return
            }

            // Video path: load as URL via loadFileRepresentation.
            let movieType = UTType.movie.identifier
            if provider.hasItemConformingToTypeIdentifier(movieType) {
                provider.loadFileRepresentation(forTypeIdentifier: movieType) { [weak self] url, error in
                    guard let self = self else { return }
                    guard let url = url, error == nil else {
                        DispatchQueue.main.async { self.parent.onCancel() }
                        return
                    }
                    // loadFileRepresentation gives us a temp URL that the
                    // system reclaims when this closure returns. Copy it to
                    // our own temp directory before yielding.
                    let dst = FileManager.default.temporaryDirectory
                        .appendingPathComponent("video-\(UUID().uuidString).\(url.pathExtension.isEmpty ? "mov" : url.pathExtension)")
                    do {
                        try FileManager.default.copyItem(at: url, to: dst)
                        DispatchQueue.main.async { self.parent.onCapture(dst) }
                    } catch {
                        debugLog("PHPicker: failed to copy video — \(error)")
                        DispatchQueue.main.async { self.parent.onCancel() }
                    }
                }
                return
            }

            parent.onCancel()
        }
    }
}

/// Permission helper for the camera. Returns true if access is (or becomes) granted.
enum CameraPermission {
    static func ensure(_ completion: @escaping (Bool) -> Void) {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        case .denied, .restricted:
            completion(false)
        @unknown default:
            completion(false)
        }
    }
}
