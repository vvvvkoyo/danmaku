// ネイティブ入力パレット（Sources/DanmakuCore/PaletteColor.swift）と同じ 8 色。
// サーバは任意の #RRGGBB を受けるが、どこから投げても同じ色が出るように揃えている。
export interface PaletteEntry {
  name: string
  hex: string
}

export const PALETTE: readonly PaletteEntry[] = [
  { name: 'white', hex: '#FFFFFF' },
  { name: 'red', hex: '#FF3333' },
  { name: 'pink', hex: '#FF8CA6' },
  { name: 'orange', hex: '#FFB833' },
  { name: 'yellow', hex: '#FFFF4D' },
  { name: 'green', hex: '#4DFF66' },
  { name: 'cyan', hex: '#4DFFFF' },
  { name: 'blue', hex: '#598CFF' },
]
