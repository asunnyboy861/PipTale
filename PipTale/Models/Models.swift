import Foundation
import CoreGraphics

struct TapEvent: Codable, Hashable, Identifiable {
    enum Kind: String, Codable { case tap, dragMove, dragEnd }
    enum Source: String, Codable { case mouseMap, inAppLog, cvDiff, cvOCR, manual }
    var id: UUID = UUID()
    var t: Double
    var x: Double
    var y: Double
    var kind: Kind
    var source: Source
    var confidence: Double
}

struct EventTrack: Codable, Hashable {
    var deviceWidth: Int
    var deviceHeight: Int
    var events: [TapEvent]
    var provenance: [String: Int]
}

struct RecordingAsset: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var file: String
    var width: Int
    var height: Int
    var fps: Double
    var duration: Double
    var hasAudio: Bool
    var origin: String
    var createdAt: Date = Date()
}

struct SceneSegment: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var start: Double
    var end: Double
    var kind: String
    var focusX: Double?
    var focusY: Double?
}

struct SceneGraph: Codable, Hashable {
    var segments: [SceneSegment]
}

struct AvatarAsset: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var file: String?
    var isBuiltIn: Bool
    var createdAt: Date = Date()
}

struct VoiceAsset: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var kind: String
    var engineID: String
    var consentConfirmed: Bool
}

struct WordTiming: Codable, Hashable {
    var w: String
    var start: Double
    var end: Double
}

struct Beat: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var start: Double
    var end: Double
    var line: String
    var visual: String
    var zoomX: Double?
    var zoomY: Double?
}

struct AudioSegment: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var start: Double
    var end: Double
    var text: String
    var audioFile: String
    var words: [WordTiming]
}

struct ReelScript: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var hook: String
    var lines: [String]
    var cta: String
    var captionText: String
    var hashtags: [String]
    var locale: String
    var provider: String
    var emphasis: [String]
    var beats: [Beat] = []
}

struct ScreenClip: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var srcStart: Double
    var srcEnd: Double
    var dstStart: Double
    var zoom: [ZoomKey]
    var ripples: [Ripple]
}

struct ZoomKey: Codable, Hashable {
    var t: Double
    var scale: Double
    var cx: Double
    var cy: Double
}

struct Ripple: Codable, Hashable {
    var t: Double
    var x: Double
    var y: Double
}

struct PresenterTrack: Codable, Hashable {
    var avatarID: UUID
    var rectX: Double
    var rectY: Double
    var rectW: Double
    var rectH: Double
    var cornerRadius: Double
    var showFrom: Double
    var showTo: Double
}

struct CaptionTrack: Codable, Hashable {
    var style: String
    var segments: [AudioSegment]
    var safeBottom: Double
}

struct AudioTrack: Codable, Hashable {
    var segments: [AudioSegment]
}

struct Overlay: Codable, Hashable, Identifiable {
    var id: UUID = UUID()
    var kind: String
    var text: String
    var rectX: Double
    var rectY: Double
    var rectW: Double
    var rectH: Double
    var from: Double
    var to: Double
}

struct Timeline: Codable, Hashable {
    var id: UUID = UUID()
    var width: Int
    var height: Int
    var fps: Int
    var duration: Double
    var screenTrack: [ScreenClip]
    var presenter: PresenterTrack?
    var captions: CaptionTrack
    var audio: AudioTrack
    var overlays: [Overlay]
}

struct Variant: Codable, Identifiable, Hashable {
    var id: String
    var hookIndex: Int
    var captionStyle: String
    var outputFile: String
    var presetName: String
    var createdAt: Date = Date()
}

struct ExportPreset: Codable, Hashable, Identifiable {
    var name: String
    var title: String
    var width: Int
    var height: Int
    var fps: Int
    var videoBitrateMbps: Double
    var codec: String
    var minDuration: Double
    var maxDuration: Double
    var maxFileMB: Double
    var id: String { name }

    static let tiktok1080 = ExportPreset(name: "tiktok1080", title: "TikTok / Reels / Shorts", width: 1080, height: 1920, fps: 30, videoBitrateMbps: 10, codec: "h264", minDuration: 5, maxDuration: 90, maxFileMB: 500)
    static let appStorePreview = ExportPreset(name: "appStorePreview", title: "App Store Preview", width: 886, height: 1920, fps: 30, videoBitrateMbps: 8, codec: "h264", minDuration: 15, maxDuration: 30, maxFileMB: 500)
    static let compact720 = ExportPreset(name: "compact720", title: "Compact 720p", width: 720, height: 1280, fps: 30, videoBitrateMbps: 5, codec: "h264", minDuration: 5, maxDuration: 90, maxFileMB: 300)
}

struct ExportIssue: Identifiable, Hashable {
    var id: UUID = UUID()
    var message: String
    var autoFixable: Bool
}

enum Plan: String, Codable {
    case free, proMonthly, proYearly, studioLifetime, team
}

struct Entitlement: Codable {
    var plan: Plan
    var expiresAt: Date?
    var originalTransactionID: String
    var verifiedAt: Date
}

struct ReelProject: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var isSample: Bool = false
    var recording: RecordingAsset
    var eventTrack: EventTrack?
    var sceneGraph: SceneGraph?
    var analysisNote: String?
    var appName: String
    var oneLine: String = ""
    var facts: [String] = []
    var scripts: [ReelScript] = []
    var selectedScriptIndex: Int = 0
    var captionStyle: String = CaptionStyle.clean.rawValue
    var visualTemplate: String = VisualTemplate.clean.rawValue
    var presenterEnabled: Bool = true
    var presenterCorner: PresenterCorner = .topRight
    var presenterScale: Double = 0.34
    var avatar: AvatarAsset = AvatarAsset(isBuiltIn: true)
    var voiceRate: Double = 0.5
    var scriptProvider: String = "template"
    var exports: [Variant] = []
    var renderedTimeline: Timeline?

    var directoryName: String { id.uuidString }
}

enum PresenterCorner: String, Codable, CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight
}

enum CaptionStyle: String, Codable, CaseIterable {
    case clean, bold, pop, karaoke

    var isPro: Bool {
        switch self {
        case .clean, .bold: return false
        case .pop, .karaoke: return true
        }
    }
}

enum VisualTemplate: String, Codable, CaseIterable {
    case clean, bold, meme, minimal

    var isPro: Bool {
        switch self {
        case .clean, .bold: return false
        case .meme, .minimal: return true
        }
    }
}
