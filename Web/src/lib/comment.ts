// DanmakuCore/CommentRequest.swift と対になるクライアント側の事前検証。
// 最終判定は常にサーバが行う。ここでの検証は「送る前に教えてあげる」UX のためで、
// 防壁ではない（ブラウザ側の検証は原理的に信用できない）。
export const MAX_TEXT_LENGTH = 200
export const FONT_SIZE_RANGE = { min: 8, max: 800 } as const
export const SPEED_RANGE = { min: 0.1, max: 20 } as const

// API が受ける文字列プリセット（旧 API 互換）。UI は使わず数値 pt で送る。
const API_SIZE_NAMES = ['small', 'medium', 'large'] as const

// 入力パレット（InputPaletteController.swift）と同じ4択。
// dot はサイズの視覚表現（●の直径 px）— ラベル文字より前注意的に伝わる。
export const SIZE_PRESETS = [
  { label: '小', points: 24, dot: 6 },
  { label: '中', points: 40, dot: 9 },
  { label: '大', points: 120, dot: 13 },
  { label: '特大', points: 300, dot: 18 },
] as const

export const SPEED_PRESETS = [
  { label: '遅', multiplier: 0.5 },
  { label: '普', multiplier: 1 },
  { label: '速', multiplier: 2 },
  { label: '爆', multiplier: 4 },
] as const

export interface CommentPayload {
  text: string
  color: string
  size: number
  speed: number
}

export function buildPayload(
  text: string,
  color: string,
  sizePt: number,
  speed: number,
): CommentPayload {
  return { text, color, size: sizePt, speed }
}

// Swift 側の text.count は書記素クラスタ単位、こちらはコードポイント単位。
// 複合絵文字などでこちらが厳しめに数えることがあるが、「クライアントの方が
// 厳しい」方向のズレは安全なので揃えるためのコストは払わない。
export function textLength(text: string): number {
  return [...text].length
}

/** 検証対象。フィクスチャ由来の任意 JSON も自前の CommentPayload も受ける。 */
export interface UnknownPayload {
  text?: unknown
  color?: unknown
  size?: unknown
  speed?: unknown
}

/** サーバが拒否する理由を送信前に返す。通るなら null。 */
export function validate(payload: UnknownPayload): string | null {
  if (typeof payload.text !== 'string') return 'text is required'
  if (payload.text.length === 0) return 'text must not be empty'
  if (textLength(payload.text) > MAX_TEXT_LENGTH) return 'text too long'

  if (payload.color !== undefined) {
    if (typeof payload.color !== 'string' || !/^#[0-9a-fA-F]{6}$/.test(payload.color)) {
      return 'color must be #RRGGBB'
    }
  }

  if (payload.size !== undefined) {
    if (typeof payload.size === 'number') {
      if (payload.size < FONT_SIZE_RANGE.min || payload.size > FONT_SIZE_RANGE.max) {
        return 'size out of range'
      }
    } else if (typeof payload.size === 'string') {
      if (!(API_SIZE_NAMES as readonly string[]).includes(payload.size)) {
        return 'unknown size preset'
      }
    } else {
      return 'size must be a number or preset name'
    }
  }

  if (payload.speed !== undefined) {
    if (
      typeof payload.speed !== 'number' ||
      payload.speed < SPEED_RANGE.min ||
      payload.speed > SPEED_RANGE.max
    ) {
      return 'speed out of range'
    }
  }

  return null
}

// ---- 対数スケールのスライダー変換 ----
// サイズ 8〜800・速度 0.1〜20 は線形だと下端が潰れて使いものにならない。
// InputPaletteController.swift の変換と同じ式。

export interface Range {
  readonly min: number
  readonly max: number
}

/** スライダー位置 0〜1 → 実値。 */
export function valueAt(position: number, range: Range): number {
  const logMin = Math.log(range.min)
  const logMax = Math.log(range.max)
  return Math.exp(logMin + (logMax - logMin) * position)
}

/** 実値 → スライダー位置 0〜1。 */
export function positionFor(value: number, range: Range): number {
  const logMin = Math.log(range.min)
  const logMax = Math.log(range.max)
  return (Math.log(value) - logMin) / (logMax - logMin)
}
