import { defineConfig } from 'vite'
import { svelte } from '@sveltejs/vite-plugin-svelte'

export default defineConfig({
  plugins: [svelte()],
  server: {
    // 開発中は vite が UI を配り、投稿だけ swift run 中の app へ中継する。
    // 本番（ngrok 公開時）は app 自身が dist を配るので、この設定は dev 専用。
    proxy: {
      '/comments': 'http://127.0.0.1:25252',
      '/healthz': 'http://127.0.0.1:25252',
    },
  },
})
