# danmaku

macOS のデスクトップ全面に、ニコニコ動画風の弾幕コメントを流すオーバーレイアプリ。
デカデカとした文字が画面を右から左に流れていく、とても無駄なアプリケーション。

## 動かし方

```sh
swift run
```

- Dock にもアプリスイッチャーにも出ない常駐型。Ctrl-C で終了する
- オーバーレイは完全にクリック透過なので、下のアプリの操作は一切邪魔しない
- 画面収録・アクセシビリティ等の権限は不要

起動したら別のターミナルから:

```sh
curl -X POST http://127.0.0.1:25252/comments -d '{"text":"こんにちは世界"}'
```

### デバッグ用フラグ

```sh
swift run danmaku --debug-tint
```

オーバーレイウィンドウに薄いピンクの色が乗る。ウィンドウが画面全体を覆っていること、
その上でクリックやタイプが下のアプリに素通しされることを目視確認するためのもの。

## HTTP API

サーバは **127.0.0.1 のみ**にバインドする（外部からは叩けない）。
ポートはデフォルト `25252`、環境変数 `DANMAKU_PORT` で変更できる。

### `POST /comments`

```jsonc
{
  "text":  "こんにちは",          // 必須。空文字・200文字超は 400
  "color": "#FF0000",            // 任意。#RRGGBB。省略時は白
  "size":  "large",              // 任意。small(24pt) / medium(40pt) / large(64pt)。省略時 medium
  "speed": 1.5                   // 任意。基準速度(240px/秒)への倍率 0.1〜10。省略時 1.0
}
```

- `200 {"ok":true}` — 受理。画面をテキストが流れる
- `400 {"ok":false,"error":"..."}` — JSON 不正・検証エラー（理由がメッセージに入る）
- `404` / `405` — 未知のパス / 対応しないメソッド

### `GET /healthz`

`200 {"ok":true}`。起動確認用。

### 例

```sh
# ふつうに流す
curl -X POST http://127.0.0.1:25252/comments -d '{"text":"888888888"}'

# でかくて赤くて速い
curl -X POST http://127.0.0.1:25252/comments \
     -d '{"text":"うおおおお","size":"large","color":"#FF4444","speed":2}'

# 弾幕
for i in $(seq 1 20); do
  curl -s -X POST http://127.0.0.1:25252/comments -d "{\"text\":\"弾幕 $i\"}" > /dev/null
done
```

## 開発

```sh
swift build   # ビルド
swift test    # DanmakuCore のユニットテスト（GUI 不要）
```

構成は 2 ターゲット:

- `Sources/DanmakuCore/` — 純粋ロジック（コメント検証、レーン割当、HTTP パーサ）。AppKit 非依存でテスト対象はここ
- `Sources/danmaku/` — AppKit / Network.framework のグルー（オーバーレイウィンドウ、Core Animation 描画、NWListener）

## 既知の制限

- 他アプリの**フルスクリーン Space の上には表示されない**ことがある（macOS の仕様上、専用フルスクリーン空間には他アプリのウィンドウを被せられない）
- マルチディスプレイはメイン画面のみ（構造上は screen ごとにウィンドウを足すだけで拡張できる）
- 画面構成の変更（ディスプレイの抜き差し・解像度変更）には追従しない。起動し直せばよい
