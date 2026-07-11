import AppKit
import DanmakuCore

/// 入力パレットの UI と入力処理。Enter で発射して開いたまま、Esc で閉じる。
@MainActor
final class InputPaletteController: NSObject, NSTextFieldDelegate, NSWindowDelegate {
    private static let panelWidth: CGFloat = 560
    private static let panelHeight: CGFloat = 96

    private let hub: DanmakuHub
    private let panel: PalettePanel
    private let textField = NSTextField()
    private let sizeSlider = NSSlider()
    private let sizeLabel = NSTextField(labelWithString: "")
    private let speedSlider = NSSlider()
    private let speedLabel = NSTextField(labelWithString: "")
    private var colorButtons: [PaletteColor: NSButton] = [:]
    // スタイル設定はパネルを閉じても保持する（次の一発をすぐ撃てるように）。
    private var selectedColor: PaletteColor = .white

    init(hub: DanmakuHub) {
        self.hub = hub
        self.panel = PalettePanel(contentRect: NSRect(
            x: 0, y: 0, width: Self.panelWidth, height: Self.panelHeight))
        super.init()
        panel.delegate = self
        panel.contentView = buildContent()
        selectColor(.white)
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
                y: frame.maxY - frame.height / 4 - Self.panelHeight))
        }
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(textField)
    }

    func hide() {
        panel.orderOut(nil)
    }

    // MARK: - UI 構築

    private func buildContent() -> NSView {
        let effect = NSVisualEffectView(frame: NSRect(
            x: 0, y: 0, width: Self.panelWidth, height: Self.panelHeight))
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

        sizeSlider.minValue = 0
        sizeSlider.maxValue = 1
        sizeSlider.target = self
        sizeSlider.action = #selector(sliderChanged)
        sizeSlider.doubleValue = Self.position(for: CommentStyle.defaultFontSize, in: Comment.fontSizeRange)
        sizeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        sizeLabel.textColor = .secondaryLabelColor

        speedSlider.minValue = 0
        speedSlider.maxValue = 1
        speedSlider.target = self
        speedSlider.action = #selector(sliderChanged)
        speedSlider.doubleValue = Self.position(for: 1.0, in: Comment.speedRange)
        speedLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        speedLabel.textColor = .secondaryLabelColor

        let swatches = NSStackView()
        swatches.orientation = .horizontal
        swatches.spacing = 6
        for color in PaletteColor.allCases {
            let button = makeSwatch(for: color)
            colorButtons[color] = button
            swatches.addArrangedSubview(button)
        }

        let sizeGroup = labeled("サイズ", control: sizeSlider, value: sizeLabel)
        let speedGroup = labeled("速度", control: speedSlider, value: speedLabel)

        let controls = NSStackView(views: [sizeGroup, swatches, speedGroup])
        controls.orientation = .horizontal
        controls.spacing = 16
        controls.distribution = .fill

        let root = NSStackView(views: [textField, controls])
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
            textField.widthAnchor.constraint(equalToConstant: Self.panelWidth - 32),
            sizeSlider.widthAnchor.constraint(equalToConstant: 90),
            speedSlider.widthAnchor.constraint(equalToConstant: 90),
        ])
        updateValueLabels()
        return effect
    }

    private func labeled(_ title: String, control: NSView, value: NSTextField) -> NSView {
        let caption = NSTextField(labelWithString: title)
        caption.font = .systemFont(ofSize: 11)
        caption.textColor = .secondaryLabelColor
        let row = NSStackView(views: [caption, control, value])
        row.orientation = .horizontal
        row.spacing = 6
        return row
    }

    private func makeSwatch(for color: PaletteColor) -> NSButton {
        let button = NSButton(title: "", target: self, action: #selector(swatchClicked(_:)))
        button.isBordered = false
        button.wantsLayer = true
        let rgb = color.rgb
        button.layer!.backgroundColor = CGColor(
            srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        button.layer!.cornerRadius = 9
        button.layer!.borderColor = NSColor.controlAccentColor.cgColor
        button.identifier = NSUserInterfaceItemIdentifier(color.rawValue)
        button.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 18),
            button.heightAnchor.constraint(equalToConstant: 18),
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

    private var currentFontSize: Double {
        Self.value(at: sizeSlider.doubleValue, in: Comment.fontSizeRange).rounded()
    }

    private var currentSpeed: Double {
        (Self.value(at: speedSlider.doubleValue, in: Comment.speedRange) * 10).rounded() / 10
    }

    // MARK: - アクション

    @objc private func sliderChanged() {
        updateValueLabels()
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

    private func updateValueLabels() {
        sizeLabel.stringValue = "\(Int(currentFontSize))pt"
        speedLabel.stringValue = String(format: "×%.1f", currentSpeed)
    }

    private func fire() {
        let text = textField.stringValue
        guard !text.isEmpty else { return }
        let style = CommentStyle(
            color: selectedColor.rgb,
            fontSize: currentFontSize,
            speedMultiplier: currentSpeed)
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
