import { useRef } from 'react';
import { motion, useScroll, useTransform } from 'framer-motion';
import { Check } from 'lucide-react';
import { InView, SectionHead } from '../ui/motion';
import { roadmap } from '../content';

/** Three phases on a line that fills as the section scrolls past. */
export default function Roadmap() {
  const ref = useRef<HTMLDivElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ['start 85%', 'end 60%'] });
  const fill = useTransform(scrollYProgress, [0, 1], [0, 1]);

  return (
    <section className="section roadmap" id="roteiro">
      <div className="container">
        <SectionHead eyebrow={roadmap.eyebrow} title={roadmap.title} lead={roadmap.lead} />
        <div className="road" ref={ref}>
          <div className="road-line" aria-hidden><motion.span style={{ scaleX: fill }} /></div>
          {roadmap.phases.map((p, i) => (
            <InView key={p.title} delay={i * 0.12} className="road-cell">
              <div className="road-dot" aria-hidden><span>{i + 1}</span></div>
              <article className="road-card">
                <div className="road-when">{p.when}</div>
                <h3>{p.title}</h3>
                <p>{p.text}</p>
                <ul>
                  {p.deliver.map(d => <li key={d}><Check size={15} strokeWidth={3} />{d}</li>)}
                </ul>
              </article>
            </InView>
          ))}
        </div>
        <InView><p className="sources">{roadmap.note}</p></InView>
      </div>
    </section>
  );
}
