import type { ReactNode } from 'react';
import { motion } from 'framer-motion';
import { Atom, Boxes, CloudLightning, Sun } from 'lucide-react';
import Counter from '../ui/Counter';
import { InView, SectionHead } from '../ui/motion';
import { numbers } from '../content';
import { EASE } from '../../lib/ease';

const ICONS = { sun: Sun, storm: CloudLightning, h2: Atom, silos: Boxes } as const;

type NumberItem = (typeof numbers.items)[number];

/** 66% as a ring that fills when it scrolls into view. */
function Ring({ pct }: { pct: number }) {
  const r = 34, c = 2 * Math.PI * r;
  return (
    <svg className="num-ring" viewBox="0 0 84 84" aria-hidden>
      <defs>
        <linearGradient id="ring-grad" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stopColor="#B7D43D" />
          <stop offset="1" stopColor="#63C5F0" />
        </linearGradient>
      </defs>
      <circle cx="42" cy="42" r={r} className="num-ring-track" />
      <motion.circle
        cx="42" cy="42" r={r}
        fill="none" stroke="url(#ring-grad)" strokeWidth="9" strokeLinecap="round"
        strokeDasharray={c}
        initial={{ strokeDashoffset: c }}
        whileInView={{ strokeDashoffset: c * (1 - pct / 100) }}
        viewport={{ once: true, amount: 0.6 }}
        transition={{ duration: 1.8, ease: EASE }}
        transform="rotate(-90 42 42)"
      />
    </svg>
  );
}

function NumberCard({ item, wide = false, extra }: { item: NumberItem; wide?: boolean; extra?: ReactNode }) {
  return (
    <div className={`num-card${wide ? ' is-wide' : ''}`}>
      <div className="num-top">
        <span className="num-note">{item.note}</span>
        {extra}
      </div>
      <div className="num-value">
        <Counter value={item.value} decimals={item.decimals} year={'year' in item && item.year} />
        {item.unit && <span className="num-unit">{item.unit}</span>}
      </div>
      <p className="num-label">{item.label}</p>
    </div>
  );
}

export default function Numbers() {
  const [km1, km2, twh, pct, year] = numbers.items;
  return (
    <section className="section numbers" id="contexto">
      <div className="container">
        <SectionHead eyebrow={numbers.eyebrow} title={numbers.title} lead={numbers.lead} />

        <div className="num-grid">
          <InView className="num-cell is-wide"><NumberCard item={km1} wide extra={<span className="num-line is-power" aria-hidden />} /></InView>
          <InView className="num-cell is-wide" delay={0.08}><NumberCard item={km2} wide extra={<span className="num-line is-gas" aria-hidden />} /></InView>
          <InView className="num-cell" delay={0.04}><NumberCard item={twh} /></InView>
          <InView className="num-cell" delay={0.12}><NumberCard item={pct} extra={<Ring pct={pct.value} />} /></InView>
          <InView className="num-cell" delay={0.2}><NumberCard item={year} /></InView>
        </div>
        <InView><p className="sources">{numbers.sources}</p></InView>

        <div className="challenge">
          <SectionHead eyebrow={numbers.challengeEyebrow} title={numbers.challengeTitle} />
          <div className="challenge-grid">
            {numbers.challenges.map((c, i) => {
              const Icon = ICONS[c.icon as keyof typeof ICONS];
              return (
                <InView key={c.title} delay={i * 0.08} className="challenge-card">
                  <span className="icon-badge"><Icon size={22} strokeWidth={2} /></span>
                  <h3>{c.title}</h3>
                  <p>{c.text}</p>
                </InView>
              );
            })}
          </div>
        </div>
      </div>
    </section>
  );
}
