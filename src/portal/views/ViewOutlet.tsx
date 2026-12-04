import { Suspense, createElement } from 'react';
import Placeholder from '../Placeholder';
import { viewFor } from './registry';

/** Renders the real view for an area and tab (lazy, with the placeholder while its chunk loads). */
export default function ViewOutlet({ area, tab }: { area: string; tab: string }) {
  const view = viewFor(area, tab);
  return view ? <Suspense fallback={<Placeholder />}>{createElement(view)}</Suspense> : null;
}
