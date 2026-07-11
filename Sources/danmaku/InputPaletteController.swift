import AppKit
import DanmakuCore

/// 入力パレットの UI と入力処理。Enter で発射して開いたまま、Esc で閉じる。
/// サイズ・速度は4択ボタンが基本で、「詳細」を開くとスライダーで微調整できる。
@MainActor
final class InputPaletteController: NSObject, NSTextFieldDelegate, NSWindowDelegate {
    private static let panelWidth: CGFloat = 600
    private static let baseHeight: CGFloat = 96
    private static let expandedHeight: CGFloat = 132

    private static let sizePresets: [(label: String, points: Double)] = [
        ("小", 24), ("中", 40), ("大", 120), ("特大", 300),
    ]
    private static let speedPresets: [(label: String, multiplier: Double)] = [
        ("遅", 0.5), ("普", 1.0), ("速", 2.0), ("爆", 4.0),
    ]

    private let hub: DanmakuHub
    private let panel: PalettePanel
    private let textField = NSTextField()
    private let sizeSegments = NSSegmentedControl()
    private let speedSegments = NSSegmentedControl()
    private let detailButton = NSButton()
    private let detailRow = NSStackView()
    private let sizeSlider = NSSlider()
    private let sizeLabel = NSTextField(labelWithString: "")
    private let speedSlider = NSSlider()
    private let speedLabel = NSTextField(labelWithString: "")
    private var colorButtons: [PaletteColor: NSButton] = [:]

    // スタイル設定はパネルを閉じても保持する（次の一発をすぐ撃てるように）。
    private var selectedColor: PaletteColor = .white
    private var fontSizeValue: Double = CommentStyle.defaultFontSize
    private var speedValue: Double = 1.0

    init(hub: DanmakuHub) {
        self.hub = hub
        self.panel = PalettePanel(contentRect: NSRect(
            x: 0, y: 0, width: Self.panelWidth, height: Self.baseHeight))
        super.init()
        panel.delegate = self
        panel.contentView = buildContent()
        selectColor(.white)
        syncControls()
    }

    // MARK: - 表示制御

    func toggle() {
        if panel.isVisible {
            hide()
        } else {
            show()
        }
    }

    func show() {
        // マウスのいる画面の水平中央・上から 1/4 に出す（Spotlight と同じ気持ち）
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
            ?? NSScreen.main
        if let frame = screen?.frame {
            panel.setFrameOrigin(NSPoint(
                x: frame.midX - Self.panelWidth / 2,
                y: frame.maxY - frame.height / 4 - panel.frame.height))
        }
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(textField)
    }

    func hide() {
        panel.orderOut(nil)
    }

    // MARK: - UI 構築

    private func buildContent() -> NSView {
        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer!.cornerRadius = 12
        effect.layer!.masksToBounds = true

        textField.placeholderString = "コメントを入力…"
        textField.font = .systemFont(ofSize: 20)
        textField.isBordered = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.delegate = self

        // ラベル文字（「サイズ」「速度」）は置かない。視覚言語をひとつに揃える:
        // サイズは●の大きさ（前注意的に伝わる）、速度は倍率の数値そのもの
        // （速度に対応する静的な見た目は存在しないので、数値が一番誠実で誤読がない）。
        configureSegments(
            sizeSegments,
            images: [5, 8, 12, 16].map { dotImage(diameter: $0) },
            action: #selector(sizeSegmentChanged))
        for (index, preset) in Self.sizePresets.enumerated() {
            sizeSegments.setToolTip("\(preset.label) \(Int(preset.points))pt", forSegment: index)
        }

        speedSegments.segmentCount = Self.speedPresets.count
        for (index, preset) in Self.speedPresets.enumerated() {
            let label = preset.multiplier == preset.multiplier.rounded()
                ? "×\(Int(preset.multiplier))"
                : "×\(preset.multiplier)"
            speedSegments.setLabel(label, forSegment: index)
            speedSegments.setWidth(38, forSegment: index)
        }
        speedSegments.segmentStyle = .roundRect
        speedSegments.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        speedSegments.target = self
        speedSegments.action = #selector(speedSegmentChanged)

        let swatches = NSStackView()
        swatches.orientation = .horizontal
        swatches.spacing = 6
        for color in PaletteColor.allCases {
            let button = makeSwatch(for: color)
            colorButtons[color] = button
            swatches.addArrangedSubview(button)
        }

        detailButton.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: "詳細調整")
        detailButton.isBordered = false
        detailButton.setButtonType(.pushOnPushOff)
        detailButton.contentTintColor = .secondaryLabelColor
        detailButton.toolTip = "スライダーで微調整"
        detailButton.target = self
        detailButton.action = #selector(toggleDetail)

        // 詳細アイコンだけ meta 操作なので右端に離す（「もっと見る」の定位置）。
        let spacer = NSView()
        spacer.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        let controls = NSStackView(views: [
            sizeSegments, speedSegments, swatches, spacer, detailButton,
        ])
        controls.orientation = .horizontal
        controls.spacing = 14

        // 詳細行: スライダーで4択の間・外の値も選べる（対数スケール）
        sizeSlider.minValue = 0
        sizeSlider.maxValue = 1
        sizeSlider.target = self
        sizeSlider.action = #selector(sizeSliderChanged)
        sizeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        sizeLabel.textColor = .secondaryLabelColor
        speedSlider.minValue = 0
        speedSlider.maxValue = 1
        speedSlider.target = self
        speedSlider.action = #selector(speedSliderChanged)
        speedLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        speedLabel.textColor = .secondaryLabelColor

        // 詳細行にもラベル文字は置かない。値表示（pt / ×）だけで意味は通じる
        detailRow.setViews([sizeSlider, sizeLabel, speedSlider, speedLabel], in: .leading)
        detailRow.orientation = .horizontal
        detailRow.spacing = 8
        detailRow.setCustomSpacing(18, after: sizeLabel)
        detailRow.isHidden = true

        let root = NSStackView(views: [textField, controls, detailRow])
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 10
        root.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 12, right: 16)
        root.translatesAutoresizingMaskIntoConstraints = false

        effect.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: effect.topAnchor),
            root.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: effect.trailingAnchor),
            textField.widthAnchor.constraint(equalToConstant: Self.panelWidth - 32),
            // 行がテキスト欄と同じ幅に広がらないとスペーサーが潰れて
            // 詳細アイコンが右端に寄らない
            controls.widthAnchor.constraint(equalTo: textField.widthAnchor),
            sizeSlider.widthAnchor.constraint(equalToConstant: 140),
            speedSlider.widthAnchor.constraint(equalToConstant: 140),
        ])
        return effect
    }

    private func configureSegments(_ control: NSSegmentedControl, images: [NSImage], action: Selector) {
        control.segmentCount = images.count
        for (index, image) in images.enumerated() {
            control.setImage(image, forSegment: index)
            control.setWidth(34, forSegment: index)
        }
        control.segmentStyle = .roundRect
        control.target = self
        control.action = action
    }

    /// ●を isTemplate な画像にする（ライト/ダーク外観に自動追従）。
    private func dotImage(diameter: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: diameter, height: diameter), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(ovalIn: rect).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    private func makeSwatch(for color: PaletteColor) -> NSButton {
        let button = NSButton(title: "", target: self, action: #selector(swatchClicked(_:)))
        button.isBordered = false
        button.wantsLayer = true
        let rgb = color.rgb
        button.layer!.backgroundColor = CGColor(
            srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        button.layer!.cornerRadius = 6.5
        button.layer!.borderColor = NSColor.controlAccentColor.cgColor
        button.identifier = NSUserInterfaceItemIdentifier(color.rawValue)
        button.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 13),
            button.heightAnchor.constraint(equalToConstant: 13),
        ])
        return button
    }

    // MARK: - 対数スケールのスライダー変換
    // サイズ 8〜800・速度 0.1〜20 は線形だと下端が潰れて使いものにならない。

    private static func value(at position: Double, in range: ClosedRange<Double>) -> Double {
        let logLower = Foundation.log(range.lowerBound)
        let logUpper = Foundation.log(range.upperBound)
        return Foundation.exp(logLower + (logUpper - logLower) * position)
    }

    private static func position(for value: Double, in range: ClosedRange<Double>) -> Double {
        let logLower = Foundation.log(range.lowerBound)
        let logUpper = Foundation.log(range.upperBound)
        return (Foundation.log(value) - logLower) / (logUpper - logLower)
    }

    // MARK: - アクション

    @objc private func sizeSegmentChanged() {
        guard sizeSegments.selectedSegment >= 0 else { return }
        fontSizeValue = Self.sizePresets[sizeSegments.selectedSegment].points
        syncControls()
    }

    @objc private func speedSegmentChanged() {
        guard speedSegments.selectedSegment >= 0 else { return }
        speedValue = Self.speedPresets[speedSegments.selectedSegment].multiplier
        syncControls()
    }

    @objc private func sizeSliderChanged() {
        fontSizeValue = Self.value(at: sizeSlider.doubleValue, in: Comment.fontSizeRange).rounded()
        syncControls()
    }

    @objc private func speedSliderChanged() {
        speedValue = (Self.value(at: speedSlider.doubleValue, in: Comment.speedRange) * 10).rounded() / 10
        syncControls()
    }

    @objc private func toggleDetail() {
        detailRow.isHidden = detailButton.state != .on
        detailButton.contentTintColor = detailRow.isHidden ? .secondaryLabelColor : .controlAccentColor
        let height = detailRow.isHidden ? Self.baseHeight : Self.expandedHeight
        var frame = panel.frame
        // 上端は固定して下に伸ばす（テキスト欄が動かないほうが打ちやすい）
        frame.origin.y += frame.height - height
        frame.size.height = height
        panel.setFrame(frame, display: true, animate: false)
    }

    @objc private func swatchClicked(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue,
              let color = PaletteColor(rawValue: id) else { return }
        selectColor(color)
    }

    private func selectColor(_ color: PaletteColor) {
        selectedColor = color
        for (paletteColor, button) in colorButtons {
            button.layer!.borderWidth = paletteColor == color ? 2.5 : 0
        }
    }

    /// 値（fontSizeValue / speedValue）を唯一の真実として、
    /// セグメント・スライダー・ラベルの表示をそこへ合わせる。
    private func syncControls() {
        sizeSegments.selectedSegment = Self.sizePresets.firstIndex { $0.points == fontSizeValue } ?? -1
        speedSegments.selectedSegment = Self.speedPresets.firstIndex { $0.multiplier == speedValue } ?? -1
        sizeSlider.doubleValue = Self.position(for: fontSizeValue, in: Comment.fontSizeRange)
        speedSlider.doubleValue = Self.position(for: speedValue, in: Comment.speedRange)
        sizeLabel.stringValue = "\(Int(fontSizeValue))pt"
        speedLabel.stringValue = String(format: "×%.1f", speedValue)
    }

    private func fire() {
        let text = textField.stringValue
        guard !text.isEmpty else { return }
        let style = CommentStyle(
            color: selectedColor.rgb,
            fontSize: fontSizeValue,
            speedMultiplier: speedValue)
        hub.post(Comment(text: text, style: style))
        // テキストだけクリアして開いたまま = 連投できる。スタイルは保持
        textField.stringValue = ""
    }

    // MARK: - NSTextFieldDelegate

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        switch commandSelector {
        case #selector(NSResponder.insertNewline(_:)):
            // 日本語 IME の変換確定 Enter を発射と誤認しない
            guard !textView.hasMarkedText() else { return false }
            fire()
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            hide()
            return true
        default:
            return false
        }
    }

    // MARK: - NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        // 外をクリックしたら閉じる（Spotlight と同じ振る舞い）
        hide()
    }
}
