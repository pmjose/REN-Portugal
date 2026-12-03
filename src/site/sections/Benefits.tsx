import type { PointerEvent } from 'react';
import { Activity, Atom, ChartLine, CloudLightning, Leaf, MessageSquareText, ScanSearch, Share2, ShieldCheck } from 'lucide-react';
import { InView, SectionHead } from '../ui/motion';
import { AnomalyViz, AskViz, BlendViz, ForecastViz, HexViz, LineageViz, ScenarioViz, ShareViz } from './BenefitViz';
import { benefits, type Benefit } from '../content';

const ICONS: Record<string, typeof Activity> = {
  forecast: ChartLine, assets: Activity, corridors: ScanSearch, climate: CloudLightning, hydrogen: Atom,
  sharing: Share2, cowork: MessageSquareText, trust: ShieldCheck, esg: Leaf,
};

const VIZ = {
  forecast: ForecastViz, anomaly: AnomalyViz, hex: HexViz, scenario: ScenarioViz, blend: BlendViz,
  share: ShareViz, ask: AskViz, lineage: LineageViz,
} as const;

/** A soft light follows the pointer across the tile. */
const spotlight = (e: PointerEvent<HTMLElement>) => {
  const r = e.currentTarget.getBoundingClientRect();
  e.currentTarget.style.setProperty('--mx', `${e.clientX - r.left}px`);
  e.currentTarget.style.setProperty('--my', `${e.clientY - r.top}px`);
};

function Tile({ b, index }: { b: Benefit; index: number }) {
  const Icon = ICONS[b.id] ?? Activity;
  const Viz = b.viz ? VIZ[b.viz] : null;
  return (
    <InView className={`bento-cell${b.wide ? ' is-wide' : ''}`} delay={(index % 3) * 0.08}>
      <article className="tile" onPointerMove={spotlight}>
        <div className="tile-head">
          <span className="icon-badge is-small"><Icon size={19} strokeWidth={2} /></span>
          <span className="tile-n">{String(index + 1).padStart(2, '0')}</span>
        </div>
        {Viz && <Viz />}
        <h3 className="tile-title">{b.title}</h3>
        <p className="tile-text">{b.text}</p>
        <ul className="tile-tech">
          {b.tech.map(t => <li key={t}>{t}</li>)}
        </ul>
      </article>
    </InView>
  );
}

export default function Benefits() {
  return (
    <section className="section benefits" id="beneficios">
      <div className="aurora is-soft" aria-hidden>
        <span className="aurora-blob is-lime" />
        <span className="aurora-blob is-sky" />
      </div>
      <div className="container">
        <SectionHead eyebrow={benefits.eyebrow} title={benefits.title} lead={benefits.lead} />
        <div className="bento">
          {benefits.items.map((b, i) => <Tile key={b.id} b={b} index={i} />)}
        </div>
      </div>
    </section>
  );
}
