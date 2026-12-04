import { useMemo, useSyncExternalStore } from 'react';

// A tiny hash router. Only `#/portal/...` paths are routes; every other hash belongs to the story page, so its
// in-page links (#contexto, #beneficios...) keep working as plain anchors.
export type Route = { view: 'story' } | { view: 'portal'; area?: string; tab?: string };

export function parseHash(hash: string): Route {
  const m = hash.match(/^#\/portal(?:\/([\w-]+))?(?:\/([\w-]+))?\/?$/);
  return m ? { view: 'portal', area: m[1], tab: m[2] } : { view: 'story' };
}

export const portalHref = (area?: string, tab?: string) => `#/portal${area ? `/${area}` : ''}${area && tab ? `/${tab}` : ''}`;

/** `replace` corrects the address (an unknown area or tab) without adding a history entry. */
export function navigate(href: string, replace = false) {
  if (window.location.hash === href) return;
  if (replace) window.location.replace(href);
  else window.location.hash = href;
}

const subscribe = (onChange: () => void) => {
  addEventListener('hashchange', onChange);
  return () => removeEventListener('hashchange', onChange);
};

export function useRoute(): Route {
  const hash = useSyncExternalStore(subscribe, () => window.location.hash, () => '');
  return useMemo(() => parseHash(hash), [hash]);
}
