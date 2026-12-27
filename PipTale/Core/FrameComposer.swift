import UIKit
import CoreGraphics

enum FrameComposer {
    static let ink = UIColor(hex: 0x0B0F14)
    static let deepTeal = UIColor(hex: 0x0D3334)
    static let teal = UIColor(hex: 0x14C8B8)
    static let amber = UIColor(hex: 0xFFB020)

    struct ScreenGeometry {
        var rect: CGRect
        var cropRect: CGRect
        var srcSize: CGSize
    }

    static func compose(
        ctx: CGContext,
        size: CGSize,
        t: Double,
        clip: ScreenClip,
        timeline: Timeline,
        screenImage: UIImage?,
        avatar: UIImage,
        watermark: Bool,
        includeAILabel: Bool
    ) {
        UIGraphicsPushContext(ctx)
        defer { UIGraphicsPopContext() }
        drawBackground(ctx: ctx, size: size)
        let geometry = drawScreen(ctx: ctx, size: size, t: t, clip: clip, image: screenImage)
        if let geometry {
            drawRipples(ctx: ctx, clip: clip, t: t, geometry: geometry)
        }
        drawPresenter(ctx: ctx, size: size, t: t, timeline: timeline, avatar: avatar)
        drawCaptions(ctx: ctx, size: size, t: t, track: timeline.captions)
        drawOverlays(ctx: ctx, size: size, t: t, overlays: timeline.overlays, includeAILabel: includeAILabel)
        if watermark {
            drawWatermark(ctx: ctx, size: size)
        }
    }

    static func roundedFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        if let descriptor = base.fontDescriptor.withDesign(.rounded) {
            return UIFont(descriptor: descriptor, size: size)
        }
        return base
    }

    private static func drawBackground(ctx: CGContext, size: CGSize) {
        let space = CGColorSpaceCreateDeviceRGB()
        if let gradient = CGGradient(colorsSpace: space, colors: [ink.cgColor, deepTeal.cgColor] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
        }
        if let glow = CGGradient(colorsSpace: space, colors: [teal.withAlphaComponent(0.22).cgColor, UIColor.clear.cgColor] as CFArray, locations: [0, 1]) {
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.4)
            ctx.drawRadialGradient(glow, startCenter: center, startRadius: 0, endCenter: center, endRadius: size.width * 0.8, options: [])
        }
    }

    private static func drawScreen(ctx: CGContext, size: CGSize, t: Double, clip: ScreenClip, image: UIImage?) -> ScreenGeometry? {
        let aspect: CGFloat
        if let image, image.size.width > 0, image.size.height > 0 {
            aspect = image.size.height / image.size.width
        } else {
            aspect = 2.1
        }
        let maxH = size.height * 0.68
        let maxW = size.width * 0.86
        var h = maxH
        var w = h / max(aspect, 0.4)
        if w > maxW {
            w = maxW
            h = w * aspect
        }
        let rect = CGRect(x: (size.width - w) / 2, y: size.height * 0.078, width: w, height: h)
        let radius = w * 0.075
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: w * 0.025), blur: w * 0.07, color: UIColor.black.withAlphaComponent(0.5).cgColor)
        ctx.setFillColor(UIColor(hex: 0x0A1016).cgColor)
        ctx.addPath(path.cgPath)
        ctx.fillPath()
        ctx.restoreGState()

        guard let image else { return nil }
        let key = Zoom.interpolate(clip.zoom, at: t) ?? ZoomKey(t: t, scale: 1, cx: 0.5, cy: 0.5)
        let scale = max(1.0, CGFloat(key.scale))
        let srcW = image.size.width
        let srcH = image.size.height
        let cropW = srcW / scale
        let cropH = srcH / scale
        let cx = CGFloat(key.cx)
        let cy = CGFloat(key.cy)
        var cropX = cx * srcW - cropW / 2
        var cropY = cy * srcH - cropH / 2
        cropX = min(max(0, cropX), max(0, srcW - cropW))
        cropY = min(max(0, cropY), max(0, srcH - cropH))
        let cropRect = CGRect(x: cropX, y: cropY, width: cropW, height: cropH)

        ctx.saveGState()
        ctx.addPath(path.cgPath)
        ctx.clip()
        if let cg = image.cgImage, let cropped = cg.cropping(to: cropRect), cropped.width > 0, cropped.height > 0 {
            UIImage(cgImage: cropped).draw(in: rect)
        } else {
            image.draw(in: rect)
        }
        ctx.restoreGState()

        ctx.addPath(path.cgPath)
        ctx.setStrokeColor(UIColor(white: 1, alpha: 0.16).cgColor)
        ctx.setLineWidth(max(2, size.width * 0.0035))
        ctx.strokePath()

        return ScreenGeometry(rect: rect, cropRect: cropRect, srcSize: image.size)
    }

    private static func drawRipples(ctx: CGContext, clip: ScreenClip, t: Double, geometry: ScreenGeometry) {
        let srcSize = geometry.srcSize
        guard srcSize.width > 0, srcSize.height > 0, geometry.cropRect.width > 0, geometry.cropRect.height > 0 else { return }
        for ripple in clip.ripples where t >= ripple.t && t <= ripple.t + 0.6 {
            let progress = CGFloat((t - ripple.t) / 0.6)
            let nx = (CGFloat(ripple.x) * srcSize.width - geometry.cropRect.minX) / geometry.cropRect.width
            let ny = (CGFloat(ripple.y) * srcSize.height - geometry.cropRect.minY) / geometry.cropRect.height
            if nx < -0.15 || nx > 1.15 || ny < -0.15 || ny > 1.15 { continue }
            let point = CGPoint(x: geometry.rect.minX + nx * geometry.rect.width, y: geometry.rect.minY + ny * geometry.rect.height)
            let radius = geometry.rect.width * (0.035 + 0.085 * progress)
            if progress < 0.35 {
                let alpha = 0.4 * (1 - progress / 0.35)
                ctx.setFillColor(teal.withAlphaComponent(alpha).cgColor)
                ctx.fillEllipse(in: CGRect(x: point.x - radius * 0.45, y: point.y - radius * 0.45, width: radius * 0.9, height: radius * 0.9))
            }
            ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.9 * (1 - progress)).cgColor)
            ctx.setLineWidth(max(3, geometry.rect.width * 0.011))
            ctx.strokeEllipse(in: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
        }
    }

    private static func isSpeaking(_ track: CaptionTrack, at t: Double) -> Bool {
        track.segments.contains { t >= $0.start && t <= $0.end }
    }

    private static func drawPresenter(ctx: CGContext, size: CGSize, t: Double, timeline: Timeline, avatar: UIImage) {
        guard let presenter = timeline.presenter, t >= presenter.showFrom, t <= presenter.showTo else { return }
        let rect = CGRect(x: presenter.rectX * size.width, y: presenter.rectY * size.height, width: presenter.rectW * size.width, height: presenter.rectH * size.height)
        let radius = min(rect.width, rect.height) * CGFloat(presenter.cornerRadius)
        let speaking = isSpeaking(timeline.captions, at: t)
        let pulse: CGFloat = speaking ? 1 + 0.028 * CGFloat(sin(t * 16)) : 1
        let drawRect = rect.insetBy(dx: rect.width * (1 - pulse) / 2, dy: rect.height * (1 - pulse) / 2)
        let path = UIBezierPath(roundedRect: drawRect, cornerRadius: radius)

        ctx.saveGState()
        ctx.addPath(path.cgPath)
        ctx.clip()
        ctx.setFillColor(UIColor(hex: 0xE3F4F1).cgColor)
        ctx.fill(drawRect)
        let imgAspect = max(avatar.size.width, 1) / max(avatar.size.height, 1)
        let boxAspect = max(drawRect.width, 1) / max(drawRect.height, 1)
        var drawSize: CGSize
        if imgAspect > boxAspect {
            drawSize = CGSize(width: drawRect.height * imgAspect, height: drawRect.height)
        } else {
            drawSize = CGSize(width: drawRect.width, height: drawRect.width / imgAspect)
        }
        let origin = CGPoint(x: drawRect.midX - drawSize.width / 2, y: drawRect.midY - drawSize.height / 2)
        avatar.draw(in: CGRect(origin: origin, size: drawSize))
        ctx.restoreGState()

        let ring = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        teal.setStroke()
        ring.lineWidth = max(4, size.width * 0.008)
        ring.stroke()

        if speaking {
            let barW = rect.width * 0.055
            let gap = rect.width * 0.03
            let baseY = rect.maxY - rect.height * 0.15
            for index in 0..<3 {
                let h = rect.height * (0.10 + 0.10 * CGFloat(abs(sin(t * 14 + Double(index) * 1.1))))
                let x = rect.midX - (barW * 3 + gap * 2) / 2 + CGFloat(index) * (barW + gap)
                let bar = UIBezierPath(roundedRect: CGRect(x: x, y: baseY - h, width: barW, height: h), cornerRadius: barW / 2)
                UIColor(hex: 0x0B0F14).withAlphaComponent(0.7).setFill()
                bar.fill()
            }
        }
    }

    private static func drawCaptions(ctx: CGContext, size: CGSize, t: Double, track: CaptionTrack) {
        let segments = track.segments
        guard let segment = segments.first(where: { t >= $0.start - 0.04 && t <= $0.end + 0.14 }) else { return }
        let words = segment.words
        guard !words.isEmpty else { return }
        let localT = t - segment.start
        var currentIndex = 0
        for (index, word) in words.enumerated() where localT >= word.start {
            currentIndex = index
        }
        let perLine = 4
        let page = currentIndex / perLine
        let chunkStart = max(0, (page - 1) * perLine)
        let chunkEnd = min(words.count, chunkStart + perLine * 2)
        let visible = Array(words[chunkStart..<chunkEnd])
        let style = CaptionStyle(rawValue: track.style) ?? .clean

        let baseSize = size.width * (style == .bold ? 0.062 : 0.056)
        let weight: UIFont.Weight = style == .clean ? .bold : .heavy
        let font = roundedFont(size: baseSize, weight: weight)

        func attributes(highlighted: Bool) -> [NSAttributedString.Key: Any] {
            var color = UIColor.white
            var strokeWidth: CGFloat = -4
            switch style {
            case .clean:
                color = .white
                strokeWidth = -3
            case .bold:
                color = .white
                strokeWidth = -8
            case .pop:
                color = highlighted ? amber : .white
                strokeWidth = -5
            case .karaoke:
                color = highlighted ? teal : .white
                strokeWidth = -4
            }
            let shadow = NSShadow()
            shadow.shadowColor = UIColor.black.withAlphaComponent(0.65)
            shadow.shadowBlurRadius = baseSize * 0.35
            shadow.shadowOffset = CGSize(width: 0, height: baseSize * 0.06)
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            return [
                .font: font,
                .foregroundColor: color,
                .strokeColor: UIColor.black.withAlphaComponent(0.9),
                .strokeWidth: strokeWidth,
                .paragraphStyle: paragraph,
                .shadow: shadow
            ]
        }

        let lineHeight = baseSize * 1.22
        let spaceWidth = ((" " as NSString).size(withAttributes: [.font: font]).width)
        let maxLineWidth = size.width * 0.88

        var lines: [[(text: String, highlighted: Bool, width: CGFloat)]] = []
        var current: [(text: String, highlighted: Bool, width: CGFloat)] = []
        var currentWidth: CGFloat = 0
        for (offset, word) in visible.enumerated() {
            let globalIndex = chunkStart + offset
            var text = word.w
            if style == .bold { text = text.uppercased() }
            let width = (text as NSString).size(withAttributes: [.font: font]).width
            let added = current.isEmpty ? width : width + spaceWidth
            if !current.isEmpty && (currentWidth + added > maxLineWidth || current.count >= perLine) {
                lines.append(current)
                current = []
                currentWidth = 0
            }
            let addWidth = current.isEmpty ? width : width + spaceWidth
            current.append((text: text, highlighted: globalIndex == currentIndex, width: width))
            currentWidth += addWidth
        }
        if !current.isEmpty { lines.append(current) }
        lines = Array(lines.suffix(2))

        let totalHeight = CGFloat(lines.count) * lineHeight
        var y = size.height * (1 - track.safeBottom) - totalHeight
        if y < size.height * 0.55 { y = size.height * 0.55 }
        for line in lines {
            let lineWidth = line.reduce(CGFloat(0)) { $0 + $1.width } + spaceWidth * CGFloat(max(line.count - 1, 0))
            var x = (size.width - lineWidth) / 2
            for item in line {
                let attrs = attributes(highlighted: item.highlighted)
                (item.text as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: attrs)
                x += item.width + spaceWidth
            }
            y += lineHeight
        }
    }

    private static func drawOverlays(ctx: CGContext, size: CGSize, t: Double, overlays: [Overlay], includeAILabel: Bool) {
        for overlay in overlays where t >= overlay.from && t <= overlay.to {
            let rect = CGRect(x: overlay.rectX * size.width, y: overlay.rectY * size.height, width: overlay.rectW * size.width, height: overlay.rectH * size.height)
            switch overlay.kind {
            case "aiLabel":
                guard includeAILabel else { continue }
                let pill = UIBezierPath(roundedRect: rect, cornerRadius: rect.height / 2)
                UIColor(white: 0, alpha: 0.55).setFill()
                pill.fill()
                let dotR = rect.height * 0.18
                let dot = UIBezierPath(ovalIn: CGRect(x: rect.minX + rect.height * 0.28, y: rect.midY - dotR, width: dotR * 2, height: dotR * 2))
                teal.setFill()
                dot.fill()
                let font = UIFont.systemFont(ofSize: rect.height * 0.52, weight: .semibold)
                let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.white.withAlphaComponent(0.95)]
                let text = overlay.text as NSString
                let textSize = text.size(withAttributes: attrs)
                text.draw(at: CGPoint(x: rect.minX + rect.height * 0.28 + dotR * 2 + rect.height * 0.2, y: rect.midY - textSize.height / 2), withAttributes: attrs)
            case "hook":
                drawHeadline(ctx: ctx, rect: rect, text: overlay.text)
            default:
                break
            }
        }
    }

    private static func drawHeadline(ctx: CGContext, rect: CGRect, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var size = rect.height * 0.5
        var font = roundedFont(size: size, weight: .heavy)
        var lines = wrap(trimmed, font: font, maxWidth: rect.width)
        while size > rect.height * 0.14 && (lines.count > 2 || lines.contains(where: { lineWidth($0, font: font) > rect.width })) {
            size *= 0.92
            font = roundedFont(size: size, weight: .heavy)
            lines = wrap(trimmed, font: font, maxWidth: rect.width)
        }
        if lines.count > 2 {
            lines = Array(lines.prefix(2))
        }
        let shadow = NSShadow()
        shadow.shadowColor = UIColor.black.withAlphaComponent(0.6)
        shadow.shadowBlurRadius = size * 0.3
        shadow.shadowOffset = CGSize(width: 0, height: size * 0.08)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UIColor.white,
            .strokeColor: UIColor.black.withAlphaComponent(0.9),
            .strokeWidth: -6,
            .paragraphStyle: paragraph,
            .shadow: shadow
        ]
        let lineHeight = size * 1.18
        let totalHeight = CGFloat(lines.count) * lineHeight
        var y = rect.midY - totalHeight / 2
        if rect.midX - rect.width / 2 > 0 {
            let maxLineWidth = lines.map { lineWidth($0, font: font) }.max() ?? 0
            let padX = size * 0.5
            let padY = size * 0.28
            let scrimWidth = maxLineWidth + padX * 2
            let scrimRect = CGRect(
                x: rect.midX - scrimWidth / 2,
                y: rect.midY - totalHeight / 2 - padY,
                width: scrimWidth,
                height: totalHeight + padY * 2
            )
            let scrim = UIBezierPath(roundedRect: scrimRect, cornerRadius: size * 0.45)
            UIColor.black.withAlphaComponent(0.58).setFill()
            scrim.fill()
        }
        for line in lines {
            let lineText = line as NSString
            let w = lineText.size(withAttributes: [.font: font]).width
            lineText.draw(at: CGPoint(x: rect.midX - w / 2, y: y), withAttributes: attrs)
            y += lineHeight
        }
    }

    private static func wrap(_ text: String, font: UIFont, maxWidth: CGFloat) -> [String] {
        let words = text.split(separator: " ").map(String.init)
        var lines: [String] = []
        var current = ""
        for word in words {
            let candidate = current.isEmpty ? word : current + " " + word
            if lineWidth(candidate, font: font) <= maxWidth || current.isEmpty {
                current = candidate
            } else {
                lines.append(current)
                current = word
            }
        }
        if !current.isEmpty { lines.append(current) }
        return lines
    }

    private static func lineWidth(_ text: String, font: UIFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }

    private static func drawWatermark(ctx: CGContext, size: CGSize) {
        let text = "Made with PipTale"
        let font = UIFont.systemFont(ofSize: size.width * 0.032, weight: .semibold)
        let shadow = NSShadow()
        shadow.shadowColor = UIColor.black.withAlphaComponent(0.6)
        shadow.shadowBlurRadius = 4
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UIColor.white.withAlphaComponent(0.88),
            .strokeColor: UIColor.black.withAlphaComponent(0.55),
            .strokeWidth: -2,
            .shadow: shadow
        ]
        let textSize = (text as NSString).size(withAttributes: attrs)
        let origin = CGPoint(x: size.width - textSize.width - size.width * 0.05, y: size.height - textSize.height - size.height * 0.016)
        (text as NSString).draw(at: origin, withAttributes: attrs)
    }
}

enum Zoom {
    static func interpolate(_ keys: [ZoomKey], at t: Double) -> ZoomKey? {
        guard let first = keys.first, let last = keys.last else { return nil }
        if t <= first.t { return first }
        if t >= last.t { return last }
        for index in 1..<keys.count where t <= keys[index].t {
            let a = keys[index - 1]
            let b = keys[index]
            let span = max(0.0001, b.t - a.t)
            let p = (t - a.t) / span
            let e = p * p * (3 - 2 * p)
            return ZoomKey(
                t: t,
                scale: a.scale + (b.scale - a.scale) * e,
                cx: a.cx + (b.cx - a.cx) * e,
                cy: a.cy + (b.cy - a.cy) * e
            )
        }
        return last
    }
}
