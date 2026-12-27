import Foundation

enum AppPaths {
    static let root: URL = {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("PipTale", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static let projects: URL = {
        let url = root.appendingPathComponent("Projects", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static let cache: URL = {
        let url = root.appendingPathComponent("Cache", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static let audioCache: URL = {
        let url = cache.appendingPathComponent("audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static let sample: URL = {
        let url = root.appendingPathComponent("Sample", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static func projectDirectory(_ id: UUID) -> URL {
        let url = projects.appendingPathComponent(id.uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func exportsDirectory(_ id: UUID) -> URL {
        let url = projectDirectory(id).appendingPathComponent("exports", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func projectFile(_ id: UUID) -> URL {
        projectDirectory(id).appendingPathComponent("project.json")
    }

    static func recordingFile(_ id: UUID, name: String) -> URL {
        projectDirectory(id).appendingPathComponent(name)
    }

    static func clearCache() {
        let fm = FileManager.default
        if let items = try? fm.contentsOfDirectory(at: cache, includingPropertiesForKeys: nil) {
            for item in items {
                try? fm.removeItem(at: item)
            }
        }
        try? fm.createDirectory(at: audioCache, withIntermediateDirectories: true)
    }
}
