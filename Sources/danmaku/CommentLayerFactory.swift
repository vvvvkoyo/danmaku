import AppKit
import DanmakuCore

/// コメント 1 件を、流すだけの状態になった CALayer に変換する。
@MainActor
enum CommentLayerFactory {
    /// 縁取りがはみ出さないよう、描画領域に足す余白（ポイント）。
    private static let strokePadding: CGFloat = 4

    static func make(comment: Comment, scale: CGFloat) -> (layer: CALayer, size: CGSize)? {
        let style = comment.style
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: style.size.fontSize),
            .foregroundColor: NSColor(
                srgbRed: style.color.red,
                green: style.color.green,
                blue: style.color.blue,
                alpha: 1),
            .strokeColor: NSColor.black,
            // 負値にすると縁取りと塗りの両方が描かれる（正値は縁取りのみ）。
            .strokeWidth: -3.0,
        ]
        let text = NSAttributedString(string: comment.text, attributes: attributes)

        let textSize = text.size()
        let size = CGSize(
            width: ceil(textSize.width) + strokePadding * 2,
            height: ceil(textSize.height) + strokePadding * 2)

        // CATextLayer は .strokeWidth を無視するため、一度ビットマップに焼いてから
        // layer.contents に載せる。コメントは生成後に変化しないのでコストは 1 回きり。
        guard let image = rasterize(text, size: size, scale: scale) else { return nil }

        let layer = CALayer()
        layer.bounds = CGRect(origin: .zero, size: size)
        layer.contentsScale = scale
        layer.contents = image
        return (layer, size)
    }

    private static func rasterize(_ text: NSAttributedString, size: CGSize, scale: CGFloat) -> CGImage? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(ceil(size.width * scale)),
            pixelsHigh: Int(ceil(size.height * scale)),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0)
        else { return nil }
        // size をポイントで設定するとピクセル数との比から Retina スケールの
        // 描画コンテキストになる。NSImage.lockFocus はスケールが環境依存になるので使わない。
        rep.size = size

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.current = context
        text.draw(at: CGPoint(x: strokePadding, y: strokePadding))
        context.flushGraphics()

        return rep.cgImage
    }
}
