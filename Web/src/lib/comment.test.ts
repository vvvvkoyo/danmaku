import { describe, expect, it } from 'vitest'
import { readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import {
  FONT_SIZE_RANGE,
  SIZE_PRESETS,
  SPEED_PRESETS,
  SPEED_RANGE,
  buildPayload,
  positionFor,
  validate,
  valueAt,
  type UnknownPayload,
} from './comment'
import { PALETTE } from './palette'

// Contract/ は Swift（DanmakuCore）のテストと共有するフィクスチャ。
// What: valid/ のリクエストは通り、invalid/ のリクエストは送信前に弾ける。
const contractDir = fileURLToPath(new URL('../../../Contract/', import.meta.url))

function fixtures(kind: 'valid' | 'invalid') {
  const dir = join(contractDir, kind)
  return readdirSync(dir)
    .filter((name) => name.endsWith('.json'))
    .sort()
    .map((name) => ({
      name,
      payload: JSON.parse(readFileSync(join(dir, name), 'utf8')) as UnknownPayload,
    }))
}

describe('contract fixtures', () => {
  for (const { name, payload } of fixtures('valid')) {
    it(`accepts valid/${name}`, () => {
      expect(validate(payload)).toBeNull()
    })
  }

  for (const { name, payload } of fixtures('invalid')) {
    it(`rejects invalid/${name}`, () => {
      expect(validate(payload)).not.toBeNull()
    })
  }
})

describe('buildPayload', () => {
  it('builds a payload that passes validation for every palette color', () => {
    for (const color of PALETTE) {
      expect(validate(buildPayload('こんにちは', color.hex, 40, 1))).toBeNull()
    }
  })

  it('builds a payload that passes validation for every size and speed preset', () => {
    for (const size of SIZE_PRESETS) {
      for (const speed of SPEED_PRESETS) {
        expect(validate(buildPayload('プリセット', '#FFFFFF', size.points, speed.multiplier))).toBeNull()
      }
    }
  })
})

describe('log-scale slider mapping', () => {
  it('maps slider endpoints to the range bounds', () => {
    expect(valueAt(0, FONT_SIZE_RANGE)).toBeCloseTo(FONT_SIZE_RANGE.min)
    expect(valueAt(1, FONT_SIZE_RANGE)).toBeCloseTo(FONT_SIZE_RANGE.max)
    expect(valueAt(0, SPEED_RANGE)).toBeCloseTo(SPEED_RANGE.min)
    expect(valueAt(1, SPEED_RANGE)).toBeCloseTo(SPEED_RANGE.max)
  })

  it('round-trips values through position and back', () => {
    for (const value of [8, 24, 40, 120, 300, 800]) {
      expect(valueAt(positionFor(value, FONT_SIZE_RANGE), FONT_SIZE_RANGE)).toBeCloseTo(value)
    }
    for (const value of [0.1, 0.5, 1, 4, 20]) {
      expect(valueAt(positionFor(value, SPEED_RANGE), SPEED_RANGE)).toBeCloseTo(value)
    }
  })

  it('keeps the default size well away from the bottom edge of the slider', () => {
    // 線形スケールだと 40pt は 800pt レンジの 4% の位置に潰れてしまう。
    // ここが 0.3 を超えていることが「対数になっている」ことの担保。
    expect(positionFor(40, FONT_SIZE_RANGE)).toBeGreaterThan(0.3)
  })
})
