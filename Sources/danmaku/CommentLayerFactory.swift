import AppKit
import CoreText
import DanmakuCore

/// コメント 1 件を、流すだけの状態になった CALayer に変換する。
@MainActor
enum CommentLayerFactory {
    private static let maxBitmapDimension: CGFloat = 16384

    static func make(comment: Comment, scale: CGFloat) -> (layer: CALayer, size: CGSize)? {
        let style = comment.style
        let font = NSFont.boldSystemFont(ofSize: style.fontSize)
        let fillColor = CGColor(
            srgbRed: style.color.red,
            green: style.color.green,
            blue: style.color.blue,
            alpha: 1)
        let strokeColor: CGColor = style.color.luminance > 0.5
            ? CGColor(gray: 0, alpha: 1)
            : CGColor(gray: 1, alpha: 1)
        // 可視フチ幅。太いと e や a のカウンター（穴）をフチが食い潰すので細めに。
        let strokeWidth = max(1.25, style.fontSize * 0.025)
        // フチはグリフ境界から strokeWidth ぶん外へ広がるので、余白もそれに合わせる。
        let strokePadding = strokeWidth + 2

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(cgColor: fillColor)!,
        ]
        let attrStr = NSAttributedString(string: comment.text, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr)

        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let size = CGSize(
            width: ceil(bounds.width) + strokePadding * 2,
            height: ceil(bounds.height) + strokePadding * 2)

        let origin = CGPoint(
            x: strokePadding - bounds.origin.x,
            y: strokePadding - bounds.origin.y)

        // CTLineDraw の .stroke 描画モードは属性の foregroundColor に上書きされて
        // フチが描かれないため、グリフパスを取り出して自前で stroke + fill する。
        let glyphPath = Self.extractGlyphPath(from: line, at: origin)

        let cappedScale = min(scale, maxBitmapDimension / max(size.width, size.height))
        guard let image = rasterize(
            glyphPath: glyphPath,
            fillColor: fillColor,
            strokeColor: strokeColor,
            strokeWidth: strokeWidth,
            size: size,
            scale: cappedScale
        ) else { return nil }

        let layer = CALayer()
        layer.bounds = CGRect(origin: .zero, size: size)
        layer.contentsScale = cappedScale
        layer.contents = image
        return (layer, size)
    }

    private static func extractGlyphPath(from line: CTLine, at origin: CGPoint) -> CGPath {
        let path = CGMutablePath()
        let runs = CTLineGetGlyphRuns(line) as! [CTRun]
        for run in runs {
            let count = CTRunGetGlyphCount(run)
            let runAttrs = CTRunGetAttributes(run) as Dictionary
            let font = runAttrs[kCTFontAttributeName] as! CTFont
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &positions)
            for i in 0..<count {
                if let gp = CTFontCreatePathForGlyph(font, glyphs[i], nil) {
                    let t = CGAffineTransform(
                        translationX: origin.x + positions[i].x,
                        y: origin.y + positions[i].y)
                    path.addPath(gp, transform: t)
                }
            }
        }
        return path
    }

    private static func rasterize(
        glyphPath: CGPath,
        fillColor: CGColor,
        strokeColor: CGColor,
        strokeWidth: CGFloat,
        size: CGSize,
        scale: CGFloat
    ) -> CGImage? {
        let pxW = Int(ceil(size.width * scale))
        let pxH = Int(ceil(size.height * scale))
        guard let ctx = CGContext(
            data: nil,
            width: pxW,
            height: pxH,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.scaleBy(x: scale, y: scale)

        // ストロークはパスの中心線に乗るため、可視幅 strokeWidth のフチを出すには
        // 2 倍幅で描き、内側半分を塗りで覆う。
        ctx.addPath(glyphPath)
        ctx.setStrokeColor(strokeColor)
        ctx.setLineWidth(strokeWidth * 2)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        ctx.addPath(glyphPath)
        ctx.setFillColor(fillColor)
        ctx.fillPath()

        return ctx.makeImage()
    }
}
