import AppKit

let app = NSApplication.shared
// Dock やアプリスイッチャーに出さない常駐型。swift run のような素の実行では
// これだけで足りる。バンドル起動時の一瞬の Dock 表示を防ぐため、
// .app 側（scripts/make-app.sh）では LSUIElement も併記している。
app.setActivationPolicy(.accessory)

// delegate はローカル変数で強参照を保持する。NSApplication.delegate は weak なので、
// 代入するだけだと即解放されて applicationDidFinishLaunching が呼ばれない。
let delegate = AppDelegate(debugTint: CommandLine.arguments.contains("--debug-tint"))
app.delegate = delegate
app.run()
