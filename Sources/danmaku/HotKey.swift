import Carbon.HIToolbox

/// ⌃⌥D のグローバルホットキー。Carbon の RegisterEventHotKey を使うのは、
/// NSEvent のグローバル監視と違ってアクセシビリティ権限が要らないため。
@MainActor
final class HotKey {
    // 変更したいときはここ。設定 UI は将来課題。
    // ⌥⌘D にしないこと: macOS の「Dock を自動的に表示/非表示」の予約
    // ショートカットで、登録は成功するのにシステム側が先に消費して届かない。
    static let keyCode = UInt32(kVK_ANSI_D)
    static let modifiers = UInt32(controlKey | optionKey)

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let onPress: () -> Void

    init(onPress: @escaping () -> Void) {
        self.onPress = onPress

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed))
        // C 関数ポインタはコンテキストをキャプチャできないため、
        // self を userData で渡すトランポリン方式にする。
        InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, _, userData in
                // GUI アプリの Carbon イベントハンドラはメイン RunLoop で呼ばれるが、
                // コンパイラはそれを知らないので assumeIsolated で明示する。
                MainActor.assumeIsolated {
                    Unmanaged<HotKey>.fromOpaque(userData!).takeUnretainedValue().onPress()
                }
                return noErr
            },
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &handlerRef)

        let hotKeyID = EventHotKeyID(signature: OSType(0x444E_4D4B), id: 1)  // "DNMK"
        RegisterEventHotKey(
            Self.keyCode, Self.modifiers, hotKeyID,
            GetEventDispatcherTarget(), 0, &hotKeyRef)
    }

    // 登録解除はしない。AppDelegate がアプリ終了まで保持する前提で、
    // プロセス終了時に OS が回収する（nonisolated deinit からは
    // 非 Sendable な Carbon の参照に触れない、という Swift 6 の制約もある）。
}
