import Foundation
import AVFoundation

struct RecordingProbe {
    var width: Int
    var height: Int
    var fps: Double
    var duration: Double
    var hasAudio: Bool
}

enum RecordingImportError: LocalizedError {
    case unreadable
    case noVideoTrack

    var errorDescription: String? {
        switch self {
        case .unreadable: return String(localized: "We couldn't read that recording. Try another video.")
        case .noVideoTrack: return String(localized: "That file has no video track. Pick a screen recording.")
        }
    }
}

enum RecordingImporter {
    static func probe(url: URL) async throws -> RecordingProbe {
        let asset = AVURLAsset(url: url)
        let duration: Double
        do {
            duration = try await asset.load(.duration).seconds
        } catch {
            throw RecordingImportError.unreadable
        }
        guard duration.isFinite, duration > 0 else { throw RecordingImportError.unreadable }
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let track = videoTracks.first else { throw RecordingImportError.noVideoTrack }
        let size = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let fps = try await track.load(.nominalFrameRate)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)

        var width = abs(size.width)
        var height = abs(size.height)
        if abs(transform.b) == 1 && abs(transform.c) == 1 {
            swap(&width, &height)
        }
        return RecordingProbe(
            width: Int(max(width, 1)),
            height: Int(max(height, 1)),
            fps: fps > 0 ? Double(fps) : 30,
            duration: duration,
            hasAudio: !audioTracks.isEmpty
        )
    }

    static func copyIntoProject(source: URL, projectID: UUID) throws -> String {
        let fm = FileManager.default
        let ext = source.pathExtension.isEmpty ? "mp4" : source.pathExtension.lowercased()
        let name = "recording.\(ext)"
        let destination = AppPaths.recordingFile(projectID, name: name)
        if fm.fileExists(atPath: destination.path) {
            try fm.removeItem(at: destination)
        }
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        try fm.copyItem(at: source, to: destination)
        return name
    }
}
