import Foundation
import AVFoundation
import CoreGraphics

struct MotionSample {
    var t: Double
    var cx: Double?
    var cy: Double?
    var energy: Double
    var changedRatio: Double
}

struct MotionAnalysisResult {
    var events: [TapEvent]
    var samples: [MotionSample]
    var deviceSize: CGSize
}

enum VideoMotionAnalyzer {
    static let gw = 36
    static let gh = 78

    static func analyze(
        url: URL,
        duration: Double,
        sampleFPS: Double = 4,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws -> MotionAnalysisResult {
        let asset = AVURLAsset(url: url)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let track = videoTracks.first else { throw RecordingImportError.noVideoTrack }
        let size = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        var width = abs(size.width)
        var height = abs(size.height)
        if abs(transform.b) == 1 && abs(transform.c) == 1 {
            swap(&width, &height)
        }
        let deviceSize = CGSize(width: max(width, 1), height: max(height, 1))

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.05, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.05, preferredTimescale: 600)
        generator.maximumSize = CGSize(width: 108, height: 234)

        let step = 1.0 / max(sampleFPS, 1)
        var samples: [MotionSample] = []
        var events: [TapEvent] = []
        var previous: [UInt8]?
        var t = 0.0
        var count = 0
        let totalSteps = max(Int(duration / step), 1)

        while t < duration {
            try Task.checkCancellation()
            let time = CMTime(seconds: min(t, max(duration - 0.02, 0)), preferredTimescale: 600)
            let cg = try await generator.image(at: time).image
            let gray = toGray(cg)
            if let prev = previous {
                let diff = diffFrames(prev, gray)
                let sample = MotionSample(t: t, cx: diff.cx, cy: diff.cy, energy: diff.energy, changedRatio: diff.ratio)
                samples.append(sample)
                if let cx = diff.cx, let cy = diff.cy, diff.changed, let conf = diff.confidence {
                    events.append(TapEvent(t: t, x: cx * deviceSize.width, y: cy * deviceSize.height, kind: .tap, source: .cvDiff, confidence: conf))
                }
            } else {
                samples.append(MotionSample(t: t, cx: nil, cy: nil, energy: 0, changedRatio: 0))
            }
            previous = gray
            t += step
            count += 1
            if count % 4 == 0 {
                progress(min(1, Double(count) / Double(totalSteps)))
            }
        }
        progress(1)
        return MotionAnalysisResult(events: dedupe(events, minGap: 0.35), samples: samples, deviceSize: deviceSize)
    }

    static func toGray(_ image: CGImage) -> [UInt8] {
        let w = gw
        let h = gh
        var buffer = [UInt8](repeating: 0, count: w * h)
        let space = CGColorSpaceCreateDeviceGray()
        buffer.withUnsafeMutableBytes { ptr in
            guard let ctx = CGContext(
                data: ptr.baseAddress,
                width: w,
                height: h,
                bitsPerComponent: 8,
                bytesPerRow: w,
                space: space,
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return }
            ctx.interpolationQuality = .low
            ctx.translateBy(x: 0, y: CGFloat(h))
            ctx.scaleBy(x: 1, y: -1)
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return buffer
    }

    struct FrameDiff {
        var cx: Double?
        var cy: Double?
        var energy: Double
        var ratio: Double
        var changed: Bool
        var confidence: Double?
    }

    static func diffFrames(_ a: [UInt8], _ b: [UInt8]) -> FrameDiff {
        let w = gw
        let h = gh
        let threshold = 26
        var sumX = 0.0
        var sumY = 0.0
        var weight = 0.0
        var changed = 0
        var totalDiff = 0.0
        for y in 0..<h {
            for x in 0..<w {
                let idx = y * w + x
                let d = abs(Int(a[idx]) - Int(b[idx]))
                totalDiff += Double(d)
                if d > threshold {
                    let v = Double(d)
                    sumX += v * Double(x)
                    sumY += v * Double(y)
                    weight += v
                    changed += 1
                }
            }
        }
        let ratio = Double(changed) / Double(w * h)
        let energy = totalDiff / Double(w * h * 255)
        guard weight > 0, ratio > 0.002, ratio < 0.55 else {
            return FrameDiff(cx: nil, cy: nil, energy: energy, ratio: ratio, changed: false, confidence: nil)
        }
        let cx = sumX / weight / Double(w)
        let cy = sumY / weight / Double(h)
        let confidence = min(0.85, 0.45 + ratio * 3.5)
        return FrameDiff(cx: cx, cy: cy, energy: energy, ratio: ratio, changed: true, confidence: confidence)
    }

    static func dedupe(_ events: [TapEvent], minGap: Double) -> [TapEvent] {
        var out: [TapEvent] = []
        for event in events.sorted(by: { $0.t < $1.t }) {
            if let last = out.last, event.t - last.t < minGap {
                if event.confidence > last.confidence {
                    out[out.count - 1] = event
                }
                continue
            }
            out.append(event)
        }
        return out
    }
}
