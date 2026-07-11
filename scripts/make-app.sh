#!/bin/sh -eu
# danmaku.app を生成する。ダブルクリック起動・ログイン項目登録ができるようにするため。
# 開発中の起動は従来どおり swift run でよい。

cd "$(dirname "$0")/.."

swift build -c release

# ブラウザ投稿ページ。ビルド成果物（静的ファイル）を Resources/web に同梱し、
# app 自身が GET で配る。開発中の UI 作業は Web/ で npm run dev（要 app 起動）。
(cd Web && npm install --no-fund --no-audit && npm run build)

APP=danmaku.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/danmaku "$APP/Contents/MacOS/danmaku"
cp -R Web/dist "$APP/Contents/Resources/web"

# LSUIElement はコード側の setActivationPolicy(.accessory) と重複するが、
# バンドル起動の瞬間に Dock アイコンが一瞬出るのを防ぐには plist 側にも要る。
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>danmaku</string>
    <key>CFBundleIdentifier</key>
    <string>app.danmaku</string>
    <key>CFBundleName</key>
    <string>danmaku</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.2.0</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

# ad-hoc 署名。--deep は非推奨だが単一バイナリなので不要。
codesign --force -s - "$APP"

echo "created: $APP (open $APP で起動)"
