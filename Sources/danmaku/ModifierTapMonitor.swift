import AppKit
import Carbon.HIToolbox
import DanmakuCore

/// 右⌘ 2連打の検出。NSEvent のグローバル監視を使うため、発火には
/// アクセシビリティ権限が必要（未許可でもエラーにはならず、単にイベントが
/// 届かない）。権限が要らない代替経路として ⌥⌘D（HotKey）が常に生きている。
@MainActor
final class ModifierTapMonitor {
    // 変更したいときはここ。左⌘はショートカットで常用されるので右⌘にしている。
    static let targetKeyCode = UInt16(kVK_RightCommand)

    private var detector = DoubleTapDetector()
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private let onDoubleTap: () -> Void

    init(onDoubleTap: @escaping () -> Void) {
        self.onDoubleTap = onDoubleTap

        // keyDown も監視するのは、「右⌘を押しながらショートカット」の繰り返しを
        // 連打と誤認しないため（間に文字キーが挟まったら仕切り直す）。
        let mask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { event in
            MainActor.assumeIsolated {
                self.handle(event)
            }
        }
        // グローバル監視は自プロセスのイベントを拾わないため、パレットが
        // キーウィンドウのときの連打（トグルで閉じる）はローカル監視で拾う。
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { event in
            MainActor.assumeIsolated {
                self.handle(event)
            }
            return event
        }
    }

    private func handle(_ event: NSEvent) {
        guard event.type == .flagsChanged else {
            detector.reset()
            return
        }
        guard event.keyCode == Self.targetKeyCode else {
            // 他の修飾キーの上げ下げも連打の中断とみなす
            detector.reset()
            return
        }
        // flagsChanged は押下と解放の両方で来る。押下（フラグが立った側）だけ数える。
        guard event.modifierFlags.contains(.command) else { return }
        if detector.press(keyCode: event.keyCode, time: event.timestamp) {
            onDoubleTap()
        }
    }

    // 監視の解除処理は持たない。AppDelegate がアプリ終了まで保持する前提。
}
