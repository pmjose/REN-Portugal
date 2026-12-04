import { createContext, useContext } from 'react';

export type Theme = 'light' | 'dark';

const KEY = 'ren-snow.theme';

/** Light by default; a visitor's choice persists across visits. */
export function initialTheme(): Theme {
  try {
    const v = localStorage.getItem(KEY);
    if (v === 'light' || v === 'dark') return v;
  } catch { /* storage blocked */ }
  return 'light';
}

export function applyTheme(theme: Theme): void {
  document.documentElement.dataset.theme = theme;
  document.querySelector('meta[name="theme-color"]')?.setAttribute('content', theme === 'dark' ? '#060A18' : '#FFFFFF');
  try { localStorage.setItem(KEY, theme); } catch { /* storage blocked */ }
}

/** One theme for the story page and the portal (see ThemeProvider). */
export const ThemeContext = createContext<{ theme: Theme; toggle: () => void }>({ theme: 'light', toggle: () => {} });

export const useTheme = () => useContext(ThemeContext);
