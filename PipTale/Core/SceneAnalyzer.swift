import Foundation
import CoreGraphics

enum SceneAnalyzer {
    static func build(samples: [MotionSample], duration: Double, events: [TapEvent]) -> SceneGraph {
        guard !samples.isEmpty, duration > 0 else {
            return SceneGraph(segments: fallbackSegments(duration: duration))
        }
        let idleThreshold = 0.0018
        var segments: [SceneSegment] = []
        var segStart = 0.0
        var segIdle = samples[0].energy < idleThreshold
        var focus: (Double, Double)? = {
            if let cx = samples[0].cx, let cy = samples[0].cy { return (cx, cy) }
            return nil
        }()

        for (i, sample) in samples.enumerated() {
            let idle = sample.energy < idleThreshold && sample.changedRatio < 0.004
            if idle != segIdle {
                if sample.t > segStart + 0.05 {
                    segments.append(SceneSegment(start: segStart, end: sample.t, kind: segIdle ? "idle" : "action", focusX: focus?.0, focusY: focus?.1))
                }
                segStart = sample.t
                segIdle = idle
                focus = nil
            } else if !idle {
                if sample.changedRatio >= 0.3 {
                    if sample.t > segStart + 0.05 {
                        segments.append(SceneSegment(start: segStart, end: sample.t, kind: "action", focusX: focus?.0, focusY: focus?.1))
                    }
                    let end = min(sample.t + 0.05, duration)
                    segments.append(SceneSegment(start: sample.t, end: end, kind: "transition", focusX: sample.cx, focusY: sample.cy))
                    segStart = end
                    focus = nil
                } else if let cx = sample.cx, let cy = sample.cy {
                    focus = (cx, cy)
                }
            }
            if i == samples.count - 1, duration > segStart + 0.05 {
                segments.append(SceneSegment(start: segStart, end: duration, kind: segIdle ? "idle" : "action", focusX: focus?.0, focusY: focus?.1))
            }
        }
        return segments.isEmpty ? SceneGraph(segments: fallbackSegments(duration: duration)) : SceneGraph(segments: segments)
    }

    private static func fallbackSegments(duration: Double) -> [SceneSegment] {
        let count = 3
        let slice = max(duration, 0.3) / Double(count)
        return (0..<count).map { i in
            SceneSegment(start: Double(i) * slice, end: min(max(duration, 0.3), Double(i + 1) * slice), kind: "action", focusX: nil, focusY: nil)
        }
    }
}
