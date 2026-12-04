import type { ReactNode } from 'react';

// ---------- Tooltip ----------
type TipProps = { active?: boolean; payload?: readonly { payload?: unknown }[] };
export type TipRow = { name: string; value: string; color?: string; ink?: boolean; strong?: boolean };
export type TipContent = { title: string; rows: TipRow[]; note?: string };

/** Recharts clones this element with the hovered datum; `render` turns the datum into a title and rows. */
export function Tip<T>({ render, active, payload }: TipProps & { render: (d: T) => TipContent }) {
  const d = active ? payload?.[0]?.payload : undefined;
  if (!d) return null;
  const { title, rows, note } = render(d as T);
  return (
    <div className="p-tip">
      <div className="p-tip-title">{title}</div>
      {rows.map(r => (
        <div key={r.name} className={`p-tip-row${r.strong ? ' is-strong' : ''}`}>
          <i className={r.ink ? 'is-ink' : undefined} style={r.color ? { background: r.color } : undefined} />
          <span>{r.name}</span>
          <b>{r.value}</b>
        </div>
      ))}
      {note && <div className="p-tip-note">{note}</div>}
    </div>
  );
}

export function Legend({ items }: { items: { label: string; color?: string; ink?: boolean; dash?: boolean; band?: boolean }[] }): ReactNode {
  return (
    <ul className="p-legend-row">
      {items.map(i => (
        <li key={i.label}>
          <i className={`${i.dash ? 'is-dash' : ''}${i.band ? ' is-band' : ''}${i.ink ? ' is-ink' : ''}`} style={i.color ? { ['--c' as string]: i.color } : undefined} />
          {i.label}
        </li>
      ))}
    </ul>
  );
}
