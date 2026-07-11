import AppKit

let app = NSApplication.shared
// Dock やアプリスイッチャーに出さない常駐型。LSUIElement の plist は不要になる。
app.setActivationPolicy(.accessory)

// delegate はローカル変数で強参照を保持する。NSApplication.delegate は weak なので、
// 代入するだけだと即解放されて applicationDidFinishLaunching が呼ばれない。
let delegate = AppDelegate(debugTint: CommandLine.arguments.contains("--debug-tint"))
app.delegate = delegate
app.run()
