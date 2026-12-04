import { useState } from 'react';
import { motion } from 'framer-motion';
import { ArrowRight } from 'lucide-react';
import { ICONS } from '../icons';
import { SOURCES, areas, groups, portal, viewCount, type Area } from '../menu';
import { portalHref } from '../../lib/route';
import { EASE } from '../../lib/ease';

function greeting(d: Date) {
  const h = d.getHours();
  return h < 12 ? portal.greeting.morning : h < 20 ? portal.greeting.afternoon : portal.greeting.evening;
}

/** One area in the directory. The title link stretches over the card; the view links sit above it. */
function AreaCard({ a }: { a: Area }) {
  const Icon = ICONS[a.icon];
  return (
    <article className="p-card">
      <div className="p-card-top">
        <span className="p-card-icon"><Icon size={20} /></span>
        <span className="p-card-count">{portal.views(a.tabs.length)}</span>
      </div>
      <h3 className="p-card-title"><a href={portalHref(a.id)} className="p-stretch">{a.name}</a></h3>
      <div className="p-card-owner">{a.owner}</div>
      <p className="p-card-text">{a.text}</p>
      <div className="p-card-tabs">
        {a.tabs.map(t => <a key={t.id} href={portalHref(a.id, t.id)} className="p-mini-tab">{t.label}</a>)}
      </div>
      <div className="p-card-foot">
        <span className="p-card-sources">{a.sources.map(s => <span key={s} className={`p-dot is-${s}`} title={SOURCES[s].label} />)}{a.sources.map(s => SOURCES[s].label).join(' · ')}</span>
        <ArrowRight size={16} className="p-card-go" aria-hidden />
      </div>
    </article>
  );
}

export default function Home() {
  const [now] = useState(() => new Date());
  const date = new Intl.DateTimeFormat('pt-PT', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' }).format(now);
  return (
    <div className="p-home">
      <section className="p-hero">
        <svg className="p-hero-mark" viewBox="0 0 33 33" aria-hidden>
          <path d="M16.3088 16.4873L0.30957 0.56189V32.4111L16.3088 16.4873Z" fill="#B7D43D" />
          <path d="M32.3093 32.4113V0.560547L16.3086 16.4875L32.3078 32.4113H32.3093Z" fill="#63C5F0" />
        </svg>
        <div className="p-hero-date">{date}</div>
        <h1 className="p-hero-title">{greeting(now)}.</h1>
        <p className="p-hero-text">{portal.homeLead(areas.length, viewCount)}</p>
        <div className="p-legend">
          {(Object.keys(SOURCES) as (keyof typeof SOURCES)[]).map(s => (
            <span key={s}><i className={`p-dot is-${s}`} />{SOURCES[s].label}</span>
          ))}
        </div>
      </section>

      {groups.map((g, gi) => (
        <motion.section
          key={g.id}
          className="p-dir"
          initial={{ opacity: 0, y: 16 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.6, delay: 0.08 + gi * 0.06, ease: EASE }}
        >
          <h2 className="p-dir-title">{g.label}</h2>
          <div className="p-dir-grid">
            {g.areas.map(a => <AreaCard key={a.id} a={a} />)}
          </div>
        </motion.section>
      ))}
    </div>
  );
}
