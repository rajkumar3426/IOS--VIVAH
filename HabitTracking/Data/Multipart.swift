import Foundation
import AVFoundation
import UniformTypeIdentifiers

/// Multipart helpers for the Team 4 submit endpoint.
///
/// team4_habit_submit.php reads proof through `$_FILES` and everything else
/// through `$_POST`, so submissions go up as multipart/form-data rather than the
/// base64-in-JSON the dynamic engine used. That also keeps videos out of a 33%
/// base64 inflation.
enum Multipart {

    struct FilePart {
        let fieldName: String
        let fileName: String
        let mimeType: String
        let data: Data
    }

    /// Reads the file at `path` into a part named `fieldName`.
    ///
    /// The server stores `time() . "_" . basename($_FILES[...]['name'])`, so the
    /// filename we send decides the stored extension — a wrong or missing one
    /// leaves an unopenable file on disk. Every picker in the app hands back a
    /// temp file it owns, so the name on disk is used when it carries an
    /// extension and is synthesised from the MIME type otherwise.
    ///
    /// Returns nil when the file cannot be read; the caller reports that as a
    /// failed submit rather than posting an empty part the server would reject.
    static func filePart(fieldName: String, path: String) -> FilePart? {
        let url = URL(fileURLWithPath: path)
        guard let data = try? Data(contentsOf: url), !data.isEmpty else {
            debugLog("[MULTIPART] Could not read any bytes from \(path)")
            return nil
        }

        let ext = url.pathExtension.lowercased()
        let mime = UTType(filenameExtension: ext)?.preferredMIMEType ?? "application/octet-stream"
        let name = ext.isEmpty ? "proof_\(Int(Date().timeIntervalSince1970)).dat"
                               : url.lastPathComponent

        debugLog("[MULTIPART] part=\(fieldName) file=\(name) mime=\(mime) bytes=\(data.count)")
        return FilePart(fieldName: fieldName, fileName: name, mimeType: mime, data: data)
    }

    /// Encodes `fields` as `$_POST` values and `file` as the single `$_FILES`
    /// entry. Keys are emitted in sorted order so a request logged twice reads
    /// the same way twice.
    static func body(boundary: String, fields: [String: String], file: FilePart?) -> Data {
        var body = Data()

        func append(_ s: String) {
            body.append(Data(s.utf8))
        }

        for key in fields.keys.sorted() {
            append("--\(boundary)\r\n")
            append("Content-Disposition: form-data; name=\"\(key)\"\r\n\r\n")
            append("\(fields[key] ?? "")\r\n")
        }

        if let file = file {
            append("--\(boundary)\r\n")
            append(
                "Content-Disposition: form-data; name=\"\(file.fieldName)\"; "
                + "filename=\"\(file.fileName)\"\r\n"
            )
            append("Content-Type: \(file.mimeType)\r\n\r\n")
            body.append(file.data)
            append("\r\n")
        }

        append("--\(boundary)--\r\n")
        return body
    }

    /// Length of a video in whole seconds, or nil when it cannot be read.
    ///
    /// Measured from the file rather than from a recording timer so a clip
    /// picked from the library is checked the same way a freshly recorded one
    /// is. Rounded up so a 12.4s clip is never reported as 12 and under-counted.
    static func videoDurationSeconds(path: String) async -> Int? {
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        guard let duration = try? await asset.load(.duration) else {
            debugLog("[MULTIPART] Could not read duration of \(path)")
            return nil
        }
        let seconds = CMTimeGetSeconds(duration)
        guard seconds.isFinite, seconds >= 0 else { return nil }
        return Int(ceil(seconds))
    }
}
