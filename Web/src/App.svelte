<script lang="ts">
  import { slide } from 'svelte/transition'
  import { renderSVG } from 'uqr'
  import { PALETTE } from './lib/palette'
  import {
    FONT_SIZE_RANGE,
    MAX_TEXT_LENGTH,
    SIZE_PRESETS,
    SPEED_PRESETS,
    SPEED_RANGE,
    buildPayload,
    positionFor,
    textLength,
    valueAt,
  } from './lib/comment'

  interface Flight {
    id: number
    text: string
    hex: string
  }

  let text = $state('')
  // 色・サイズ・速度は「値」が唯一の真実。プリセットボタンやスライダーは
  // その値へのショートカットで、値がプリセットに一致するときだけ選択表示になる
  // （ネイティブパレットと同じ考え方）。
  let color = $state('#FFFFFF')
  let fontSize = $state(40)
  let speed = $state(1)
  let detailOpen = $state(false)
  let sending = $state(false)
  let qrOpen = $state(false)
  const qrSvg = $derived(renderSVG(location.href))
  let notice = $state<{ kind: 'paused' | 'error'; message: string } | null>(null)
  let flights = $state<Flight[]>([])
  let inputEl = $state<HTMLInputElement>()
  let seq = 0

  const remaining = $derived(MAX_TEXT_LENGTH - textLength(text))
  const canSend = $derived(text.trim().length > 0 && remaining >= 0 && !sending)
  const sizePosition = $derived(positionFor(fontSize, FONT_SIZE_RANGE))
  const speedPosition = $derived(positionFor(speed, SPEED_RANGE))

  function isSameColor(a: string, b: string): boolean {
    return a.toLowerCase() === b.toLowerCase()
  }

  function onSizeSlider(event: Event) {
    const position = Number((event.currentTarget as HTMLInputElement).value) / 1000
    fontSize = Math.round(valueAt(position, FONT_SIZE_RANGE))
  }

  function onSpeedSlider(event: Event) {
    const position = Number((event.currentTarget as HTMLInputElement).value) / 1000
    speed = Math.round(valueAt(position, SPEED_RANGE) * 10) / 10
  }

  function onColorPicker(event: Event) {
    color = (event.currentTarget as HTMLInputElement).value
  }

  async function send() {
    if (!canSend) return

    sending = true
    notice = null
    const sent = text
    try {
      const res = await fetch('/comments', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify(buildPayload(sent, color, fontSize, speed)),
      })
      if (res.ok) {
        flights = [...flights, { id: seq++, text: sent, hex: color }]
        text = ''
      } else if (res.status === 503) {
        notice = { kind: 'paused', message: 'いま一時停止中みたい。再開されるまで待ってね' }
      } else {
        const body = await res.json().catch(() => null)
        notice = { kind: 'error', message: body?.error ?? `送信に失敗したよ（${res.status}）` }
      }
    } catch {
      notice = { kind: 'error', message: 'サーバに届かなかったよ。URL が生きてるか確認してね' }
    } finally {
      sending = false
      inputEl?.focus()
    }
  }

  function landed(id: number) {
    flights = flights.filter((f) => f.id !== id)
  }

  function submit(event: Event) {
    event.preventDefault()
    void send()
  }

  function onKeydown(event: KeyboardEvent) {
    // 日本語 IME の変換確定 Enter で誤送信しないよう isComposing を見る
    // （keyCode 229 は変換中の Enter を isComposing にしない古い WebKit 向け）。
    if (event.key !== 'Enter' || event.isComposing || event.keyCode === 229) return
    event.preventDefault()
    void send()
  }
</script>

<main style="--accent: {color}">
  <header>
    <h1>danmaku</h1>
    <p>弾幕、しよう。</p>
  </header>

  <form onsubmit={submit}>
    <div class="stage">
      <input
        bind:this={inputEl}
        bind:value={text}
        placeholder="コメントを入力…"
        autocomplete="off"
        enterkeyhint="send"
        onkeydown={onKeydown}
      />
      {#each flights as flight (flight.id)}
        <span class="flight" style="color: {flight.hex}" onanimationend={() => landed(flight.id)}>
          {flight.text}
        </span>
      {/each}
      <span class="count" class:warn={remaining < 20} class:over={remaining < 0}>
        {remaining}
      </span>
    </div>

    <div class="controls">
      <div class="presets" role="radiogroup" aria-label="サイズ">
        {#each SIZE_PRESETS as preset (preset.points)}
          <button
            type="button"
            class="preset"
            class:selected={fontSize === preset.points}
            role="radio"
            aria-checked={fontSize === preset.points}
            title="{preset.label} {preset.points}pt"
            onclick={() => (fontSize = preset.points)}
          >
            <span class="dot" style="--d: {preset.dot}px"></span>
          </button>
        {/each}
      </div>

      <div class="presets" role="radiogroup" aria-label="速度">
        {#each SPEED_PRESETS as preset (preset.multiplier)}
          <button
            type="button"
            class="preset speed"
            class:selected={speed === preset.multiplier}
            role="radio"
            aria-checked={speed === preset.multiplier}
            title={preset.label}
            onclick={() => (speed = preset.multiplier)}
          >
            ×{preset.multiplier}
          </button>
        {/each}
      </div>

      <button
        type="button"
        class="detail-toggle"
        class:open={detailOpen}
        title="スライダーで微調整"
        aria-expanded={detailOpen}
        onclick={() => (detailOpen = !detailOpen)}
      >
        <svg viewBox="0 0 16 16" width="16" height="16" aria-hidden="true">
          <g stroke="currentColor" stroke-width="1.5" stroke-linecap="round">
            <line x1="2" y1="4" x2="14" y2="4" />
            <line x1="2" y1="8" x2="14" y2="8" />
            <line x1="2" y1="12" x2="14" y2="12" />
          </g>
          <g fill="currentColor">
            <circle cx="11" cy="4" r="2.1" />
            <circle cx="5" cy="8" r="2.1" />
            <circle cx="9" cy="12" r="2.1" />
          </g>
        </svg>
      </button>
    </div>

    <div class="colors" role="radiogroup" aria-label="色">
      {#each PALETTE as entry (entry.name)}
        <button
          type="button"
          class="swatch"
          class:selected={isSameColor(entry.hex, color)}
          style="--swatch: {entry.hex}"
          role="radio"
          aria-checked={isSameColor(entry.hex, color)}
          aria-label={entry.name}
          onclick={() => (color = entry.hex)}
        ></button>
      {/each}
    </div>

    {#if detailOpen}
      <div class="detail" transition:slide={{ duration: 180 }}>
        <label class="detail-row">
          <span class="detail-name">サイズ</span>
          <input
            type="range"
            min="0"
            max="1000"
            value={Math.round(sizePosition * 1000)}
            oninput={onSizeSlider}
          />
          <span class="detail-value">{fontSize}pt</span>
        </label>
        <label class="detail-row">
          <span class="detail-name">速度</span>
          <input
            type="range"
            min="0"
            max="1000"
            value={Math.round(speedPosition * 1000)}
            oninput={onSpeedSlider}
          />
          <span class="detail-value">×{speed.toFixed(1)}</span>
        </label>
        <label class="detail-row">
          <span class="detail-name">色</span>
          <input type="color" value={color} oninput={onColorPicker} />
          <span class="detail-value">{color.toUpperCase()}</span>
        </label>
      </div>
    {/if}

    <button class="send" type="submit" disabled={!canSend}>送信</button>
  </form>

  {#if notice}
    <p class="notice {notice.kind}">{notice.message}</p>
  {/if}

  <button class="qr-toggle" type="button" onclick={() => (qrOpen = !qrOpen)}>
    {qrOpen ? 'QR を閉じる' : 'このページの QR コードを表示'}
  </button>

  {#if qrOpen}
    <div class="qr" transition:slide={{ duration: 180 }}>
      {@html qrSvg}
    </div>
  {/if}
</main>

<style>
  main {
    width: min(28rem, 100%);
    display: grid;
    gap: 1.4rem;
  }

  header {
    text-align: center;
  }

  h1 {
    margin: 0;
    font-size: 1.5rem;
    font-weight: 800;
    letter-spacing: 0.35em;
    text-indent: 0.35em; /* letter-spacing は末尾にも付くため中央が右にズレるのを補正 */
  }

  header p {
    margin: 0.4rem 0 0;
    font-size: 0.82rem;
    color: #8b90a0;
  }

  form {
    display: grid;
    gap: 1rem;
  }

  .stage {
    position: relative;
  }

  .stage input {
    width: 100%;
    padding: 0.95rem 3.4rem 0.95rem 1.1rem;
    font-size: 1.05rem;
    font-family: inherit;
    color: inherit;
    background: rgba(255, 255, 255, 0.04);
    border: 1px solid rgba(255, 255, 255, 0.14);
    border-radius: 0.9rem;
    outline: none;
    caret-color: var(--accent);
    transition:
      border-color 0.25s ease,
      box-shadow 0.25s ease;
  }

  .stage input:focus {
    border-color: var(--accent);
    box-shadow: 0 0 0 3px color-mix(in srgb, var(--accent) 25%, transparent);
  }

  .count {
    position: absolute;
    right: 1rem;
    top: 50%;
    translate: 0 -50%;
    font-size: 0.75rem;
    font-variant-numeric: tabular-nums;
    color: #6b7080;
    pointer-events: none;
    transition: color 0.2s ease;
  }

  .count.warn {
    color: #ffb833;
  }

  .count.over {
    color: #ff5c5c;
    font-weight: 700;
  }

  .flight {
    position: absolute;
    left: 1.1rem;
    top: 50%;
    max-width: calc(100% - 2.2rem);
    overflow: hidden;
    white-space: nowrap;
    font-size: 1.05rem;
    font-weight: 700;
    pointer-events: none;
    text-shadow: 0 0 14px currentColor;
    animation: launch 0.7s cubic-bezier(0.3, 0, 0.2, 1) forwards;
  }

  @keyframes launch {
    0% {
      transform: translate(0, -50%);
      opacity: 1;
    }
    100% {
      transform: translate(min(42vw, 22rem), -52%);
      opacity: 0;
    }
  }

  .controls {
    display: flex;
    align-items: center;
    gap: 0.9rem;
    flex-wrap: wrap;
  }

  .presets {
    display: flex;
    gap: 0.15rem;
    padding: 0.2rem;
    background: rgba(255, 255, 255, 0.04);
    border-radius: 0.7rem;
  }

  .preset {
    min-width: 2.1rem;
    height: 1.9rem;
    display: grid;
    place-items: center;
    padding: 0 0.45rem;
    border: none;
    border-radius: 0.5rem;
    background: transparent;
    color: #8b90a0;
    font-family: inherit;
    font-size: 0.78rem;
    font-variant-numeric: tabular-nums;
    cursor: pointer;
    transition:
      color 0.2s ease,
      background-color 0.2s ease;
  }

  .preset:hover {
    color: #c6cad6;
  }

  .preset.selected {
    color: #0d0f14;
    background: var(--accent);
    font-weight: 700;
  }

  .dot {
    width: var(--d);
    height: var(--d);
    border-radius: 50%;
    background: currentColor;
  }

  .detail-toggle {
    margin-left: auto;
    width: 2.1rem;
    height: 2.1rem;
    display: grid;
    place-items: center;
    border: none;
    border-radius: 0.6rem;
    background: transparent;
    color: #6b7080;
    cursor: pointer;
    transition:
      color 0.2s ease,
      background-color 0.2s ease;
  }

  .detail-toggle:hover {
    color: #c6cad6;
  }

  .detail-toggle.open {
    color: var(--accent);
    background: color-mix(in srgb, var(--accent) 12%, transparent);
  }

  .colors {
    display: flex;
    gap: 0.55rem;
    padding-left: 5px;
  }

  .swatch {
    width: 1.45rem;
    height: 1.45rem;
    padding: 0;
    border: none;
    border-radius: 50%;
    background: var(--swatch);
    cursor: pointer;
    transition:
      transform 0.18s cubic-bezier(0.34, 1.56, 0.64, 1),
      box-shadow 0.18s ease;
  }

  .swatch:hover {
    transform: scale(1.15);
  }

  .swatch.selected {
    transform: scale(1.22);
    box-shadow:
      0 0 0 2px #0d0f14,
      0 0 0 4px var(--swatch),
      0 0 16px color-mix(in srgb, var(--swatch) 60%, transparent);
  }

  .detail {
    display: grid;
    gap: 0.55rem;
    padding: 0.8rem 0.9rem;
    background: rgba(255, 255, 255, 0.03);
    border: 1px solid rgba(255, 255, 255, 0.07);
    border-radius: 0.8rem;
  }

  .detail-row {
    display: grid;
    grid-template-columns: 3.2rem 1fr 3.6rem;
    align-items: center;
    gap: 0.7rem;
  }

  .detail-name {
    font-size: 0.75rem;
    color: #8b90a0;
  }

  .detail-value {
    font-size: 0.75rem;
    font-variant-numeric: tabular-nums;
    color: #c6cad6;
    text-align: right;
  }

  input[type='range'] {
    width: 100%;
    height: 0.9rem;
    accent-color: var(--accent);
    background: transparent;
    cursor: pointer;
  }

  input[type='color'] {
    width: 2.6rem;
    height: 1.6rem;
    padding: 0;
    border: 1px solid rgba(255, 255, 255, 0.14);
    border-radius: 0.4rem;
    background: transparent;
    cursor: pointer;
  }

  .send {
    padding: 0.9rem;
    font-size: 1.05rem;
    font-weight: 800;
    font-family: inherit;
    letter-spacing: 0.2em;
    text-indent: 0.2em;
    color: #0d0f14;
    background: var(--accent);
    border: none;
    border-radius: 0.9rem;
    cursor: pointer;
    box-shadow: 0 6px 24px color-mix(in srgb, var(--accent) 30%, transparent);
    transition:
      background-color 0.3s ease,
      box-shadow 0.3s ease,
      transform 0.12s ease,
      opacity 0.2s ease;
  }

  .send:hover:enabled {
    transform: translateY(-1px);
  }

  .send:active:enabled {
    transform: scale(0.98);
  }

  .send:disabled {
    opacity: 0.35;
    cursor: default;
  }

  .notice {
    margin: 0;
    padding: 0.7rem 1rem;
    font-size: 0.85rem;
    border-radius: 0.7rem;
    animation: slide-in 0.25s ease;
  }

  .notice.paused {
    color: #ffd88a;
    background: rgba(255, 184, 51, 0.12);
  }

  .notice.error {
    color: #ff9c9c;
    background: rgba(255, 92, 92, 0.12);
  }

  .qr-toggle {
    padding: 0;
    border: none;
    background: none;
    color: #6b7080;
    font-family: inherit;
    font-size: 0.78rem;
    cursor: pointer;
    text-align: center;
    transition: color 0.2s ease;
  }

  .qr-toggle:hover {
    color: #c6cad6;
  }

  .qr {
    display: grid;
    place-items: center;
  }

  .qr :global(svg) {
    width: min(14rem, 100%);
    height: auto;
    border-radius: 0.8rem;
  }

  @keyframes slide-in {
    from {
      opacity: 0;
      translate: 0 0.3rem;
    }
    to {
      opacity: 1;
      translate: 0 0;
    }
  }
</style>
