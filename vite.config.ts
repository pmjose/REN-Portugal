import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// https://vite.dev/config/
export default defineConfig({
  // Relative base: the same build works at pmjose.github.io/REN-Portugal/ and from a local preview.
  base: './',
  plugins: [react()],
})
