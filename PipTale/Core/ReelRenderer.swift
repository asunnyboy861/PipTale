import Foundation
import AVFoundation
import CoreImage
import UIKit

enum ReelRenderError: LocalizedError {
    case cancelled
    case missingAssets
    case writerFailed(String)

    var errorDescription: String? {
        switch self {
        case .cancelled:
            return String(localized: "Rendering was cancelled.")
        case .missingAssets:
            return String(localized: "Some media is missing. Try reopening the project.")
        case .writerFailed(let message):
            return message.isEmpty ? String(localized: "Export failed. Please try again.") : message
        }
    }
}

struct RenderOptions {
    var preset: ExportPreset
    var watermark: Bool
    var includeAILabel: Bool
    var outputURL: URL
    var projectDir: URL
    var avatarImage: UIImage
    var recordingURL: URL
}

private final class OnceFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false

    func trySet() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if done { return false }
        done = true
        return true
    }
}

private final class ClipFrameDecoder {
    private let asset: AVURLAsset
    private let track: AVAssetTrack
    private let ciContext: CIContext
    private var reader: AVAssetReader?
    private var output: AVAssetReaderTrackOutput?
    private var pending: CMSampleBuffer?
    private var currentImage: CGImage?

    init(asset: AVURLAsset, track: AVAssetTrack, ciContext: CIContext) {
        self.asset = asset
        self.track = track
        self.ciContext = ciContext
    }

    func begin(clip: ScreenClip) {
        cancel()
        guard let reader = try? AVAssetReader(asset: asset) else { return }
        let start = max(0, clip.srcStart)
        let end = max(clip.srcEnd, start + 0.05)
        reader.timeRange = CMTimeRange(
            start: CMTime(seconds: start, preferredTimescale: 600),
            end: CMTime(seconds: end, preferredTimescale: 600)
        )
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ])
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { return }
        reader.add(output)
        guard reader.startReading() else { return }
        self.reader = reader
        self.output = output
        pending = nil
        currentImage = nil
    }

    func cancel() {
        reader?.cancelReading()
        reader = nil
        output = nil
        pending = nil
        currentImage = nil
    }

    private func peekPTS() -> Double? {
        if pending == nil {
            pending = output?.copyNextSampleBuffer()
        }
        guard let sample = pending else { return nil }
        let pts = CMSampleBufferGetPresentationTimeStamp(sample).seconds
        return pts.isFinite ? pts : nil
    }

    func image(at sourceTime: Double) -> CGImage? {
        while let pts = peekPTS(), pts <= sourceTime + 0.02, let sample = pending {
            pending = nil
            guard let pixelBuffer = CMSampleBufferGetImageBuffer(sample) else { continue }
            let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
            if let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) {
                currentImage = cgImage
            }
        }
        return currentImage
    }
}

private final class FrameLoopContext: @unchecked Sendable {
    let timeline: Timeline
    let options: RenderOptions
    let width: Int
    let height: Int
    let fps: Int
    let totalFrames: Int
    let canvasSize: CGSize
    let colorSpace: CGColorSpace
    let adaptor: AVAssetWriterInputPixelBufferAdaptor
    let decoder: ClipFrameDecoder
    let clips: [ScreenClip]

    private let stateLock = NSLock()
    private var nextIndex = 0
    private var currentClipIndex = -1
    private var isCancelled = false

    var cancelled: Bool {
        get {
            stateLock.lock()
            defer { stateLock.unlock() }
            return isCancelled
        }
        set {
            stateLock.lock()
            isCancelled = newValue
            stateLock.unlock()
        }
    }

    init(
        timeline: Timeline,
        options: RenderOptions,
        width: Int,
        height: Int,
        fps: Int,
        totalFrames: Int,
        adaptor: AVAssetWriterInputPixelBufferAdaptor,
        decoder: ClipFrameDecoder
    ) {
        self.timeline = timeline
        self.options = options
        self.width = width
        self.height = height
        self.fps = fps
        self.totalFrames = totalFrames
        self.canvasSize = CGSize(width: width, height: height)
        self.colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        self.adaptor = adaptor
        self.decoder = decoder
        self.clips = timeline.screenTrack
    }

    func renderNext() -> Int? {
        stateLock.lock()
        let index = nextIndex
        nextIndex += 1
        stateLock.unlock()
        guard index < totalFrames else { return nil }
        autoreleasepool {
            let t = Double(index) / Double(fps)
            var clipIndex = clips.firstIndex { t >= $0.dstStart && t < $0.dstStart + ($0.srcEnd - $0.srcStart) }
            if clipIndex == nil {
                clipIndex = t < (clips.first?.dstStart ?? 0) ? clips.indices.first : clips.indices.last
            }
            guard let resolvedIndex = clipIndex else { return }
            let clip = clips[resolvedIndex]
            if resolvedIndex != currentClipIndex {
                decoder.begin(clip: clip)
                currentClipIndex = resolvedIndex
            }
            let sourceTime = min(clip.srcStart + (t - clip.dstStart), clip.srcEnd)
            let screenCG = decoder.image(at: max(clip.srcStart, sourceTime))
            let screenImage = screenCG.map { UIImage(cgImage: $0) }

            guard let pool = adaptor.pixelBufferPool else { return }
            var pixelBufferOut: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBufferOut)
            guard let pixelBuffer = pixelBufferOut else { return }
            CVPixelBufferLockBaseAddress(pixelBuffer, [])
            if let base = CVPixelBufferGetBaseAddress(pixelBuffer) {
                if let ctx = CGContext(
                    data: base,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
                    space: colorSpace,
                    bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
                ) {
                    ctx.translateBy(x: 0, y: CGFloat(height))
                    ctx.scaleBy(x: 1, y: -1)
                    FrameComposer.compose(
                        ctx: ctx,
                        size: canvasSize,
                        t: t,
                        clip: clip,
                        timeline: timeline,
                        screenImage: screenImage,
                        avatar: options.avatarImage,
                        watermark: options.watermark,
                        includeAILabel: options.includeAILabel
                    )
                }
            }
            CVPixelBufferUnlockBaseAddress(pixelBuffer, [])
            let pts = CMTime(value: CMTimeValue(index), timescale: CMTimeScale(fps))
            adaptor.append(pixelBuffer, withPresentationTime: pts)
        }
        return index
    }
}

enum ReelRenderer {
    static let previewPreset = ExportPreset(
        name: "preview540",
        title: "Preview",
        width: 540,
        height: 960,
        fps: 24,
        videoBitrateMbps: 2.5,
        codec: "h264",
        minDuration: 1,
        maxDuration: 120,
        maxFileMB: 300
    )

    static func render(
        timeline: Timeline,
        options: RenderOptions,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let preset = options.preset
        let width = preset.width
        let height = preset.height
        let fps = max(preset.fps, 1)
        let duration = min(timeline.duration, preset.maxDuration)
        guard duration > 0.4, !timeline.screenTrack.isEmpty else { throw ReelRenderError.missingAssets }

        let fm = FileManager.default
        try? fm.removeItem(at: options.outputURL)
        try? fm.createDirectory(at: options.outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        let recordingAsset = AVURLAsset(url: options.recordingURL)
        guard let videoTrack = try await recordingAsset.loadTracks(withMediaType: .video).first else {
            throw ReelRenderError.missingAssets
        }

        let mixURL = mixAudio(segments: timeline.audio.segments, duration: duration)
        let audioSamples = loadAudioSamples(from: mixURL)

        let writer = try AVAssetWriter(outputURL: options.outputURL, fileType: .mp4)
        var audioInput: AVAssetWriterInput?
        if !audioSamples.isEmpty {
            let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 192000
            ])
            input.expectsMediaDataInRealTime = false
            if writer.canAdd(input) {
                writer.add(input)
                audioInput = input
            }
        }
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: Int(preset.videoBitrateMbps * 1_000_000),
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoMaxKeyFrameIntervalKey: 60,
                AVVideoExpectedSourceFrameRateKey: fps
            ]
        ]
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoInput.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: videoInput,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height
            ]
        )
        guard writer.canAdd(videoInput) else {
            if let mixURL { try? fm.removeItem(at: mixURL) }
            throw ReelRenderError.writerFailed(String(localized: "Export failed. Please try again."))
        }
        writer.add(videoInput)
        guard writer.startWriting() else {
            if let mixURL { try? fm.removeItem(at: mixURL) }
            throw ReelRenderError.writerFailed(writer.error?.localizedDescription ?? String(localized: "Export failed. Please try again."))
        }
        writer.startSession(atSourceTime: .zero)

        let ciContext = CIContext(options: [.workingColorSpace: NSNull()])
        let decoder = ClipFrameDecoder(asset: recordingAsset, track: videoTrack, ciContext: ciContext)
        let totalFrames = max(1, Int(duration * Double(fps)))
        let context = FrameLoopContext(
            timeline: timeline,
            options: options,
            width: width,
            height: height,
            fps: fps,
            totalFrames: totalFrames,
            adaptor: adaptor,
            decoder: decoder
        )

        let videoDone = OnceFlag()
        let audioDone = OnceFlag()
        let group = DispatchGroup()
        group.enter()
        if audioInput != nil { group.enter() }

        let videoQueue = DispatchQueue(label: "com.zzoutuo.PipTale.export.video")
        let audioQueue = DispatchQueue(label: "com.zzoutuo.PipTale.export.audio")

        videoInput.requestMediaDataWhenReady(on: videoQueue) {
            while videoInput.isReadyForMoreMediaData {
                if context.cancelled {
                    if videoDone.trySet() {
                        videoInput.markAsFinished()
                        group.leave()
                    }
                    if let audioInput, audioDone.trySet() {
                        audioInput.markAsFinished()
                        group.leave()
                    }
                    return
                }
                guard let index = context.renderNext() else {
                    if videoDone.trySet() {
                        videoInput.markAsFinished()
                        group.leave()
                    }
                    return
                }
                if index % 12 == 0 {
                    progress(min(0.86, Double(index) / Double(totalFrames) * 0.86))
                }
            }
        }

        if let audioInput {
            let samples = audioSamples
            var sampleIndex = 0
            audioInput.requestMediaDataWhenReady(on: audioQueue) {
                while audioInput.isReadyForMoreMediaData {
                    if context.cancelled {
                        if audioDone.trySet() {
                            audioInput.markAsFinished()
                            group.leave()
                        }
                        return
                    }
                    if sampleIndex >= samples.count {
                        if audioDone.trySet() {
                            audioInput.markAsFinished()
                            group.leave()
                        }
                        return
                    }
                    audioInput.append(samples[sampleIndex])
                    sampleIndex += 1
                }
            }
        }

        await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                group.notify(queue: .global()) {
                    continuation.resume()
                }
            }
        } onCancel: {
            context.cancelled = true
        }

        decoder.cancel()
        if let mixURL { try? fm.removeItem(at: mixURL) }

        if context.cancelled {
            writer.cancelWriting()
            throw ReelRenderError.cancelled
        }

        progress(0.95)
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            writer.finishWriting {
                continuation.resume()
            }
        }
        guard writer.status == .completed else {
            throw ReelRenderError.writerFailed(writer.error?.localizedDescription ?? String(localized: "Export failed. Please try again."))
        }
        progress(1.0)
    }

    private static func loadAudioSamples(from url: URL?) -> [CMSampleBuffer] {
        guard let url else { return [] }
        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .audio).first else { return [] }
        guard let reader = try? AVAssetReader(asset: asset) else { return [] }
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        guard reader.canAdd(output) else { return [] }
        reader.add(output)
        guard reader.startReading() else { return [] }
        var samples: [CMSampleBuffer] = []
        while let sample = output.copyNextSampleBuffer() {
            samples.append(sample)
        }
        return samples
    }

    private static func mixAudio(segments: [AudioSegment], duration: Double) -> URL? {
        let valid = segments.filter { !$0.audioFile.isEmpty }
        guard !valid.isEmpty else { return nil }
        let sampleRate = 44100.0
        guard let outFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 2, interleaved: false) else { return nil }
        let totalFrames = AVAudioFrameCount(max(duration, 0.2) * sampleRate)
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: totalFrames) else { return nil }
        outBuffer.frameLength = totalFrames
        guard let dst = outBuffer.floatChannelData else { return nil }
        for channel in 0..<2 {
            memset(dst[channel], 0, Int(totalFrames) * MemoryLayout<Float>.size)
        }
        for segment in valid {
            guard segment.start < duration else { continue }
            let url = AppPaths.audioCache.appendingPathComponent(segment.audioFile)
            guard let file = try? AVAudioFile(forReading: url) else { continue }
            let srcFrames = AVAudioFrameCount(file.length)
            guard srcFrames > 0, let srcBuffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: srcFrames) else { continue }
            do {
                try file.read(into: srcBuffer)
            } catch {
                continue
            }
            guard let srcData = srcBuffer.floatChannelData else { continue }
            let srcSampleRate = file.processingFormat.sampleRate
            guard srcSampleRate > 0 else { continue }
            let ratio = srcSampleRate / sampleRate
            let startFrame = Int(segment.start * sampleRate)
            guard startFrame < Int(totalFrames) else { continue }
            let available = Int(totalFrames) - startFrame
            let outCount = min(Int(Double(srcFrames) / ratio), available)
            guard outCount > 0 else { continue }
            let maxSrcIndex = Int(srcFrames) - 1
            for i in 0..<outCount {
                let srcPos = Double(i) * ratio
                let i0 = min(Int(srcPos), maxSrcIndex)
                let i1 = min(i0 + 1, maxSrcIndex)
                let frac = Float(srcPos - Double(i0))
                let s0 = srcData[0][i0]
                let s1 = srcData[0][i1]
                let sample = (s0 + (s1 - s0) * frac) * 0.92
                dst[0][startFrame + i] += sample
                dst[1][startFrame + i] += sample
            }
        }
        let fm = FileManager.default
        try? fm.createDirectory(at: AppPaths.cache, withIntermediateDirectories: true)
        let mixURL = AppPaths.cache.appendingPathComponent("mix-\(UUID().uuidString).caf")
        guard let outFile = try? AVAudioFile(forWriting: mixURL, settings: outFormat.settings) else { return nil }
        do {
            try outFile.write(from: outBuffer)
        } catch {
            return nil
        }
        return mixURL
    }
}
