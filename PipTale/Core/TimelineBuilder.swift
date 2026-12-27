import Foundation
import CoreGraphics

enum TimelineBuilder {
    static let canvasWidth = 1080
    static let canvasHeight = 1920
    static let fps = 30

    static func build(project: ReelProject, script: ReelScript, segments: [AudioSegment], includeAILabel: Bool = true) -> Timeline {
        let tailPad = 0.35
        let narrationEnd = segments.last?.end ?? 4.0
        let duration = max(narrationEnd + tailPad, 3.0)
        let srcDuration = max(project.recording.duration, 0.1)
        let taps = (project.eventTrack?.events ?? [])
            .filter { $0.kind == .tap }
            .sorted { $0.t < $1.t }

        let ranges = screenRanges(taps: taps, srcDuration: srcDuration, targetDuration: duration)
        var clips: [ScreenClip] = []
        var cursor = 0.0
        for range in ranges {
            let length = range.end - range.start
            guard length > 0.05 else { continue }
            var zoomKeys: [ZoomKey] = []
            var ripples: [Ripple] = []
            for tap in taps {
                let nx = clamp01(tap.x / max(Double(project.recording.width), 1), min: 0.16, max: 0.84)
                let ny = clamp01(tap.y / max(Double(project.recording.height), 1), min: 0.16, max: 0.84)
                if tap.t >= range.start, tap.t <= range.end {
                    let local = tap.t - range.start
                    zoomKeys.append(ZoomKey(t: max(0, local - 0.18), scale: 1.0, cx: nx, cy: ny))
                    zoomKeys.append(ZoomKey(t: max(0.01, local + 0.02), scale: 1.35, cx: nx, cy: ny))
                    zoomKeys.append(ZoomKey(t: min(length, local + 1.0), scale: 1.35, cx: nx, cy: ny))
                    zoomKeys.append(ZoomKey(t: min(length, local + 1.25), scale: 1.0, cx: nx, cy: ny))
                    ripples.append(Ripple(t: cursor + local, x: nx, y: ny))
                }
            }
            zoomKeys.sort { $0.t < $1.t }
            clips.append(ScreenClip(srcStart: range.start, srcEnd: range.end, dstStart: cursor, zoom: zoomKeys, ripples: ripples))
            cursor += length
        }
        if clips.isEmpty {
            clips = [ScreenClip(srcStart: 0, srcEnd: min(srcDuration, duration), dstStart: 0, zoom: [], ripples: [])]
        }

        let canvas = CGSize(width: canvasWidth, height: canvasHeight)
        var presenter: PresenterTrack?
        if project.presenterEnabled {
            let w = min(max(project.presenterScale, 0.2), 0.46)
            let h = w * (canvas.width / canvas.height)
            let margin = 0.045
            let isLeft = project.presenterCorner == .topLeft || project.presenterCorner == .bottomLeft
            let isTop = project.presenterCorner == .topLeft || project.presenterCorner == .topRight
            let x = isLeft ? margin : 1 - margin - w
            let y = isTop ? 0.085 : (0.80 - h)
            presenter = PresenterTrack(
                avatarID: project.avatar.id,
                rectX: x,
                rectY: y,
                rectW: w,
                rectH: h,
                cornerRadius: 0.24,
                showFrom: min(0.4, duration * 0.2),
                showTo: max(0.6, duration - 0.15)
            )
        }

        var overlays: [Overlay] = []
        if includeAILabel {
            overlays.append(Overlay(kind: "aiLabel", text: "AI-generated", rectX: 0.05, rectY: 0.028, rectW: 0.36, rectH: 0.036, from: 0.12, to: duration))
        }
        let hookEnd = min(duration, max((segments.first?.end ?? 2.4), 1.2))
        let hookOnLeft = project.presenterCorner == .topLeft
        if hookOnLeft {
            overlays.append(Overlay(kind: "hook", text: script.hook, rectX: 0.45, rectY: 0.095, rectW: 0.51, rectH: 0.14, from: 0.18, to: hookEnd))
        } else {
            overlays.append(Overlay(kind: "hook", text: script.hook, rectX: 0.05, rectY: 0.095, rectW: 0.58, rectH: 0.14, from: 0.18, to: hookEnd))
        }

        let track = CaptionTrack(style: project.captionStyle, segments: segments, safeBottom: 0.105)
        return Timeline(
            width: canvasWidth,
            height: canvasHeight,
            fps: fps,
            duration: duration,
            screenTrack: clips,
            presenter: presenter,
            captions: track,
            audio: AudioTrack(segments: segments),
            overlays: overlays
        )
    }

    private static func clamp01(_ value: Double, min low: Double, max high: Double) -> Double {
        Swift.min(Swift.max(value, low), high)
    }

    private struct TimeRange {
        var start: Double
        var end: Double
        var length: Double { end - start }
    }

    private static func screenRanges(taps: [TapEvent], srcDuration: Double, targetDuration: Double) -> [TimeRange] {
        var ranges: [TimeRange] = []
        if !taps.isEmpty {
            for tap in taps {
                let start = max(0, tap.t - 1.1)
                let end = min(srcDuration, tap.t + 2.0)
                guard end > start else { continue }
                if let last = ranges.last, start <= last.end + 0.15 {
                    ranges[ranges.count - 1].end = max(last.end, end)
                } else {
                    ranges.append(TimeRange(start: start, end: end))
                }
            }
        }
        if ranges.isEmpty {
            ranges = [TimeRange(start: 0, end: min(srcDuration, max(targetDuration, 0.3)))]
        }

        var total = ranges.reduce(0) { $0 + $1.length }

        if total >= targetDuration {
            var remaining = targetDuration
            var trimmed: [TimeRange] = []
            for range in ranges {
                if remaining <= 0.02 { break }
                let take = min(range.length, remaining)
                trimmed.append(TimeRange(start: range.start, end: range.start + take))
                remaining -= take
            }
            return trimmed
        }

        if srcDuration >= targetDuration {
            var guardCount = 0
            while total < targetDuration - 0.01 && guardCount < 4000 {
                guardCount += 1
                let step = min(0.25, targetDuration - total)
                for index in ranges.indices {
                    if total >= targetDuration - 0.01 { break }
                    let leftBound = index == 0 ? 0 : ranges[index - 1].end
                    let rightBound = index == ranges.count - 1 ? srcDuration : ranges[index + 1].start
                    let growLeft = min(step / 2, ranges[index].start - leftBound)
                    let growRight = min(step / 2, rightBound - ranges[index].end)
                    ranges[index].start -= growLeft
                    ranges[index].end += growRight
                    total += growLeft + growRight
                }
                if ranges.allSatisfy({ $0.start <= 1e-6 || $0.end >= srcDuration - 1e-6 }) {
                    let maxCapacity = ranges.reduce(0) { $0 + $1.length }
                    if total >= maxCapacity - 0.01 { break }
                }
            }
            total = ranges.reduce(0) { $0 + $1.length }
        }

        if total < targetDuration - 0.01 {
            var looped = ranges
            var extra = total
            let base = ranges
            var safety = 0
            while extra < targetDuration - 0.01 && safety < 50 {
                safety += 1
                for range in base {
                    if extra >= targetDuration - 0.01 { break }
                    looped.append(range)
                    extra += range.length
                }
            }
            ranges = looped
            total = extra
        }

        if total > targetDuration + 0.02 {
            var remaining = targetDuration
            var trimmed: [TimeRange] = []
            for range in ranges {
                if remaining <= 0.02 { break }
                let take = min(range.length, remaining)
                trimmed.append(TimeRange(start: range.start, end: range.start + take))
                remaining -= take
            }
            return trimmed
        }
        return ranges
    }
}
