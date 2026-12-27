import Foundation
import AVFoundation

@MainActor
final class VoiceEngine {
    static let shared = VoiceEngine()

    static let gapBetweenSegments: Double = 0.18

    private var previewSynthesizer: AVSpeechSynthesizer?
    private var previewDelegate: SpeechPreviewDelegate?

    struct ClipResult {
        var url: URL
        var duration: Double
        var words: [WordTiming]
    }

    func previewSpeech(text: String, rate: Double) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let synth = previewSynthesizer ?? AVSpeechSynthesizer()
        previewSynthesizer = synth
        if let delegate = previewDelegate {
            synth.delegate = delegate
        }
        if synth.isSpeaking {
            synth.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = Float(clampRate(rate))
        synth.speak(utterance)
    }

    func stopPreview() {
        previewSynthesizer?.stopSpeaking(at: .immediate)
    }

    private func clampRate(_ rate: Double) -> Double {
        min(max(rate, 0.38), 0.58)
    }

    func segments(for script: ReelScript, rate: Double, projectID: UUID) async -> [AudioSegment] {
        let texts = [script.hook] + script.lines + [script.cta]
        var segments: [AudioSegment] = []
        var cursor = 0.0
        for (index, text) in texts.enumerated() {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = cacheKey(text: trimmed, rate: rate)
            let clip = await clip(for: trimmed, rate: rate, key: key)
            let start = index == 0 ? 0.0 : cursor + Self.gapBetweenSegments
            let end = start + clip.duration
            segments.append(AudioSegment(start: start, end: end, text: trimmed, audioFile: clip.url.lastPathComponent, words: clip.words))
            cursor = end
        }
        return segments
    }

    private func cacheKey(text: String, rate: Double) -> String {
        var hash: UInt64 = 1469598103934665603
        for scalar in text.unicodeScalars {
            hash ^= UInt64(scalar.value)
            hash = hash &* 1099511628211
        }
        let rateTag = Int((rate * 100).rounded())
        hash ^= UInt64(rateTag)
        hash = hash &* 1099511628211
        return String(hash, radix: 16)
    }

    private func clip(for text: String, rate: Double, key: String) async -> ClipResult {
        let audioURL = AppPaths.audioCache.appendingPathComponent("\(key).caf")
        let sidecarURL = AppPaths.audioCache.appendingPathComponent("\(key).json")

        if FileManager.default.fileExists(atPath: audioURL.path),
           let data = try? Data(contentsOf: sidecarURL),
           let meta = try? JSONDecoder().decode(ClipMeta.self, from: data),
           meta.duration > 0.1 {
            return ClipResult(url: audioURL, duration: meta.duration, words: meta.words)
        }

        let duration = await synthesizeToFile(text: text, rate: rate, url: audioURL)
        var words: [WordTiming] = []
        var finalDuration = duration
        if finalDuration > 0.05 {
            words = Self.estimateWordTimings(text: text, duration: finalDuration)
        } else {
            finalDuration = Self.estimatedDuration(text: text)
            writeSilence(to: audioURL, duration: finalDuration)
            words = Self.estimateWordTimings(text: text, duration: finalDuration)
        }
        let meta = ClipMeta(duration: finalDuration, words: words)
        if let data = try? JSONEncoder().encode(meta) {
            try? data.write(to: sidecarURL)
        }
        return ClipResult(url: audioURL, duration: finalDuration, words: words)
    }

    private struct ClipMeta: Codable {
        var duration: Double
        var words: [WordTiming]
    }

    static func estimateWordTimings(text: String, duration: Double) -> [WordTiming] {
        let words = text.split(separator: " ").map(String.init)
        guard !words.isEmpty else { return [] }
        let weights = words.map { Double($0.count) + 1.0 }
        let total = max(weights.reduce(0, +), 1)
        var t = 0.0
        var out: [WordTiming] = []
        for (word, weight) in zip(words, weights) {
            let d = duration * weight / total
            out.append(WordTiming(w: word, start: t, end: t + d))
            t += d
        }
        return out
    }

    static func estimatedDuration(text: String) -> Double {
        let count = text.split(separator: " ").count
        return max(0.75, Double(max(count, 1)) * 0.36 + 0.35)
    }

    private final class SynthState: @unchecked Sendable {
        let lock = NSLock()
        var file: AVAudioFile?
        var sampleRate: Double = 22050
        var error: Error?
        var completed = false
        var synthesizer: AVSpeechSynthesizer?
        var continuation: CheckedContinuation<Void, Never>?

        func finish() -> Bool {
            lock.lock()
            defer { lock.unlock() }
            if completed { return false }
            completed = true
            return true
        }
    }

    private func synthesizeToFile(text: String, rate: Double, url: URL) async -> Double {
        try? FileManager.default.removeItem(at: url)
        let state = SynthState()
        let timeoutTask = Task { [state] in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            state.lock.lock()
            let shouldResume = !state.completed
            state.completed = true
            let cont = state.continuation
            state.continuation = nil
            state.lock.unlock()
            if shouldResume { cont?.resume() }
        }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            state.continuation = cont
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
            utterance.rate = Float(clampRate(rate))
            let synth = AVSpeechSynthesizer()
            state.synthesizer = synth
            synth.write(utterance) { buffer in
                guard let pcm = buffer as? AVAudioPCMBuffer else { return }
                if pcm.frameLength == 0 {
                    if state.finish() {
                        state.lock.lock()
                        let c = state.continuation
                        state.continuation = nil
                        state.lock.unlock()
                        c?.resume()
                    }
                    return
                }
                state.lock.lock()
                if state.file == nil {
                    let settings = pcm.format.settings
                    state.file = try? AVAudioFile(forWriting: url, settings: settings)
                    state.sampleRate = pcm.format.sampleRate
                }
                do {
                    try state.file?.write(from: pcm)
                } catch {
                    state.error = error
                }
                state.lock.unlock()
            }
        }
        timeoutTask.cancel()
        state.synthesizer = nil
        state.lock.lock()
        let file = state.file
        state.file = nil
        let sr = state.sampleRate
        let hadError = state.error != nil
        state.lock.unlock()
        guard !hadError, let audioFile = file ?? (try? AVAudioFile(forReading: url)), audioFile.length > 0 else {
            return 0
        }
        let length = (try? AVAudioFile(forReading: url))?.length ?? audioFile.length
        return sr > 0 ? Double(length) / sr : 0
    }

    private func writeSilence(to url: URL, duration: Double) {
        try? FileManager.default.removeItem(at: url)
        guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 22050, channels: 1, interleaved: false) else { return }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(duration * 22050)) else { return }
        buffer.frameLength = buffer.frameCapacity
        if let data = buffer.floatChannelData?[0] {
            for i in 0..<Int(buffer.frameLength) { data[i] = 0 }
        }
        guard let file = try? AVAudioFile(forWriting: url, settings: format.settings) else { return }
        try? file.write(from: buffer)
    }
}

final class SpeechPreviewDelegate: NSObject, AVSpeechSynthesizerDelegate {}
