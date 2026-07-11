import AppKit
import DanmakuCore

/// 折り返しに合わせて縦に伸びる NSTextField。素の NSTextField は編集中に
/// intrinsicContentSize を再計算しないため、行数が増えても高さが変わらない。
private final class GrowingTextField: NSTextField {
    override var intrinsicContentSize: NSSize {
        let width = preferredMaxLayoutWidth > 0 ? preferredMaxLayoutWidth : bounds.width
        guard width > 0, let font else { return super.intrinsicContentSize }
        // セルではなく stringValue から測る。編集中のセルは field editor と
        // 同期しておらず古い高さを返すことがある。
        let text = stringValue.isEmpty ? " " : stringValue
        let rect = (text as NSString).boundingRect(
            with: NSSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin],
            attributes: [.font: font])
        return NSSize(width: NSView.noIntrinsicMetric, height: ceil(rect.height) + 4)
    }

    override func textDidChange(_ notification: Notification) {
        super.textDidChange(notification)
        invalidateIntrinsicContentSize()
    }
}

/// 入力パレットの UI と入力処理。Enter で発射して開いたまま、⌥Enter で改行、
/// Esc で閉じる。サイズ・速度は4択ボタンが基本で、詳細を開くと真下に
/// 対応するスライダー列が現れる（上下のカラムを揃えて対応関係を見せる）。
@MainActor
final class InputPaletteController: NSObject, NSTextFieldDelegate, NSWindowDelegate {
    // コントロール行の実測 ≈496pt（●セグメント136 + ×セグメント152 +
    // スウォッチ146 + 詳細アイコン + 間隔）に余白を足した値。
    // これより広いと右側が間延びし、狭いとスペーサーが潰れる。
    private static let panelWidth: CGFloat = 560
    private static let contentWidth: CGFloat = panelWidth - 32

    private static let sizePresets: [(label: String, points: Double)] = [
        ("小", 24), ("中", 40), ("大", 120), ("特大", 300),
    ]
    private static let speedPresets: [(label: String, multiplier: Double)] = [
        ("遅", 0.5), ("普", 1.0), ("速", 2.0), ("爆", 4.0),
    ]

    private let hub: DanmakuHub
    private let panel: PalettePanel
    private let textField = GrowingTextField()
    private let sizeSegments = NSSegmentedControl()
    private let speedSegments = NSSegmentedControl()
    private let swatches = NSStackView()
    private let detailButton = NSButton()
    private let detailRow = NSView()
    private let sizeSlider = NSSlider()
    private let sizeLabel = NSTextField(labelWithString: "")
    private let speedSlider = NSSlider()
    private let speedLabel = NSTextField(labelWithString: "")
    private let colorWell = NSColorWell(style: .minimal)
    private var colorButtons: [PaletteColor: NSButton] = [:]

    // スタイル設定はパネルを閉じても保持する（次の一発をすぐ撃てるように）。
    // 色は RGB 値が唯一の真実。スウォッチはその値へのショートカットにすぎない
    // （カラーウェルの自由色も同格に扱えるように、選択状態を列挙で持たない）。
    private var colorValue: CommentStyle.RGB = .white
    private var fontSizeValue: Double = CommentStyle.defaultFontSize
    private var speedValue: Double = 1.0

    init(hub: DanmakuHub) {
        self.hub = hub
        self.panel = PalettePanel(contentRect: NSRect(
            x: 0, y: 0, width: Self.panelWidth, height: 100))
        super.init()
        panel.delegate = self
        panel.contentView = buildContent()
        NSColorPanel.shared.showsAlpha = false
        syncControls()
        updatePanelHeight()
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

    var debugInfo: String {
        "palette visible=\(panel.isVisible) frame=\(panel.frame) screens=\(NSScreen.screens.map(\.frame))"
    }

    /// 開発用フック（DANMAKU_DEBUG_PALETTE）から複数行の伸縮を検証するための入口。
    func debugSetText(_ text: String) {
        textField.stringValue = text
        textField.invalidateIntrinsicContentSize()
        updatePanelHeight()
    }

    func hide() {
        // 置き去りのカラーピッカーは次に開くまで宙に浮くので道連れにする
        if NSColorPanel.sharedColorPanelExists, NSColorPanel.shared.isVisible {
            NSColorPanel.shared.orderOut(nil)
        }
        panel.orderOut(nil)
    }

    // MARK: - UI 構築

    private func buildContent() -> NSView {
        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        // 角丸は layer.cornerRadius ではなく maskImage で切る。layer のクリップは
        // 描画結果にしか効かず、背後のブラー領域が四角のまま残って
        // 「角丸の下に四角い板がいる」見た目になる。
        effect.maskImage = Self.roundedRectMask(cornerRadius: 12)

        textField.placeholderString = "コメントを入力…"
        textField.font = .systemFont(ofSize: 20)
        textField.isBordered = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.delegate = self
        // 折り返して縦に伸びる（パネルの高さは updatePanelHeight が追従させる）
        textField.usesSingleLineMode = false
        textField.cell?.wraps = true
        textField.cell?.isScrollable = false
        textField.maximumNumberOfLines = 0
        textField.preferredMaxLayoutWidth = Self.contentWidth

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

        buildDetailRow()

        let root = NSStackView(views: [textField, controls, detailRow])
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 10
        root.edgeInsets = NSEdgeInsets(top: 14, left: 16, bottom: 12, right: 16)
        root.translatesAutoresizingMaskIntoConstraints = false

        effect.addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: effect.topAnchor),
            root.bottomAnchor.constraint(equalTo: effect.bottomAnchor),
            root.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
            root.trailingAnchor.constraint(equalTo: effect.trailingAnchor),
            textField.widthAnchor.constraint(equalToConstant: Self.contentWidth),
            // 行がテキスト欄と同じ幅に広がらないとスペーサーが潰れて
            // 詳細アイコンが右端に寄らない
            controls.widthAnchor.constraint(equalTo: textField.widthAnchor),
            detailRow.widthAnchor.constraint(equalTo: textField.widthAnchor),
        ])
        // 詳細行と上段をまたぐ制約は、両者が root 配下に揃った後でしか
        // 張れない（共通の祖先がいない時点で activate すると NSException になり、
        // AppKit に握りつぶされて以降の初期化が静かに死ぬ）。
        NSLayoutConstraint.activate([
            sizeSlider.leadingAnchor.constraint(equalTo: sizeSegments.leadingAnchor),
            sizeLabel.trailingAnchor.constraint(equalTo: sizeSegments.trailingAnchor),
            sizeSlider.trailingAnchor.constraint(equalTo: sizeLabel.leadingAnchor, constant: -6),

            speedSlider.leadingAnchor.constraint(equalTo: speedSegments.leadingAnchor),
            speedLabel.trailingAnchor.constraint(equalTo: speedSegments.trailingAnchor),
            speedSlider.trailingAnchor.constraint(equalTo: speedLabel.leadingAnchor, constant: -6),

            colorWell.leadingAnchor.constraint(equalTo: swatches.leadingAnchor),
        ])
        return effect
    }

    /// 詳細行はスタックにせず、上段の各コントロールに端を合わせて置く。
    /// 「4択の真下にそのスライダー」という対応が縦の整列で読めるようにするため。
    /// 上段とまたぐ制約は root 組み立て後に buildContent 側で張る。
    private func buildDetailRow() {
        sizeSlider.minValue = 0
        sizeSlider.maxValue = 1
        sizeSlider.target = self
        sizeSlider.action = #selector(sizeSliderChanged)
        sizeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        sizeLabel.textColor = .secondaryLabelColor
        sizeLabel.alignment = .right
        speedSlider.minValue = 0
        speedSlider.maxValue = 1
        speedSlider.target = self
        speedSlider.action = #selector(speedSliderChanged)
        speedLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        speedLabel.textColor = .secondaryLabelColor
        speedLabel.alignment = .right
        colorWell.target = self
        colorWell.action = #selector(colorWellChanged)
        colorWell.toolTip = "スウォッチ以外の色"

        for view in [sizeSlider, sizeLabel, speedSlider, speedLabel, colorWell] {
            view.translatesAutoresizingMaskIntoConstraints = false
            detailRow.addSubview(view)
            view.centerYAnchor.constraint(equalTo: detailRow.centerYAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            detailRow.heightAnchor.constraint(equalToConstant: 26),
            sizeLabel.widthAnchor.constraint(equalToConstant: 42),
            speedLabel.widthAnchor.constraint(equalToConstant: 38),
            colorWell.widthAnchor.constraint(equalToConstant: 44),
        ])
        detailRow.isHidden = true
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

    /// 9-slice で任意サイズに伸びる角丸マスク。
    private static func roundedRectMask(cornerRadius radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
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
        updatePanelHeight()
    }

    @objc private func swatchClicked(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue,
              let color = PaletteColor(rawValue: id) else { return }
        colorValue = color.rgb
        syncControls()
    }

    @objc private func colorWellChanged() {
        guard let srgb = colorWell.color.usingColorSpace(.sRGB) else { return }
        colorValue = CommentStyle.RGB(
            red: srgb.redComponent,
            green: srgb.greenComponent,
            blue: srgb.blueComponent)
        syncControls()
    }

    /// 値（colorValue / fontSizeValue / speedValue）を唯一の真実として、
    /// セグメント・スライダー・スウォッチ・カラーウェルの表示をそこへ合わせる。
    private func syncControls() {
        sizeSegments.selectedSegment = Self.sizePresets.firstIndex { $0.points == fontSizeValue } ?? -1
        speedSegments.selectedSegment = Self.speedPresets.firstIndex { $0.multiplier == speedValue } ?? -1
        sizeSlider.doubleValue = Self.position(for: fontSizeValue, in: Comment.fontSizeRange)
        speedSlider.doubleValue = Self.position(for: speedValue, in: Comment.speedRange)
        sizeLabel.stringValue = "\(Int(fontSizeValue))pt"
        speedLabel.stringValue = String(format: "×%.1f", speedValue)
        for (paletteColor, button) in colorButtons {
            button.layer!.borderWidth = paletteColor.rgb == colorValue ? 2.5 : 0
        }
        colorWell.color = NSColor(
            srgbRed: colorValue.red, green: colorValue.green, blue: colorValue.blue, alpha: 1)
    }

    /// 中身（テキストの行数・詳細行の開閉）に合わせてパネルの高さを変える。
    /// 上端を固定して下に伸ばす — テキスト欄が動かないほうが打ちやすい。
    private func updatePanelHeight() {
        guard let content = panel.contentView else { return }
        content.layoutSubtreeIfNeeded()
        let height = content.fittingSize.height
        guard abs(height - panel.frame.height) > 0.5 else { return }
        var frame = panel.frame
        frame.origin.y += frame.height - height
        frame.size.height = height
        panel.setFrame(frame, display: true)
    }

    private func fire() {
        let text = textField.stringValue
        guard !text.isEmpty else { return }
        let style = CommentStyle(
            color: colorValue,
            fontSize: fontSizeValue,
            speedMultiplier: speedValue)
        hub.post(Comment(text: text, style: style))
        // テキストだけクリアして開いたまま = 連投できる。スタイルは保持
        textField.stringValue = ""
        textField.invalidateIntrinsicContentSize()
        updatePanelHeight()
    }

    // MARK: - NSTextFieldDelegate

    func controlTextDidChange(_ notification: Notification) {
        // 折り返しで行数が変わったらパネルごと伸縮させる
        textField.invalidateIntrinsicContentSize()
        updatePanelHeight()
    }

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
            // ⌥Enter（insertNewlineIgnoringFieldEditor）は既定動作に任せて改行になる
            return false
        }
    }

    // MARK: - NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        // 外をクリックしたら閉じる（Spotlight と同じ振る舞い）。ただし
        // カラーピッカー（自アプリ内の別ウィンドウ）へ移っただけなら開いたまま。
        // 新しいキーウィンドウの確定は resign より後なので 1 ターン待って見る。
        Task { @MainActor [weak self] in
            guard let self, self.panel.isVisible else { return }
            if NSApp.keyWindow == nil {
                self.hide()
            }
        }
    }
}
