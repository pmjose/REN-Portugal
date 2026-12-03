import { BookOpen, Cloud, Cpu, Gauge, Layers, MapPinned } from 'lucide-react';
import { InView, SectionHead } from '../ui/motion';
import { why } from '../content';

const ICONS: Record<string, typeof Cloud> = { managed: Cloud, open: BookOpen, eu: MapPinned, elastic: Gauge, ai: Cpu, one: Layers };

export default function Why() {
  return (
    <section className="section why" id="porque">
      <div className="container">
        <SectionHead eyebrow={why.eyebrow} title={why.title} center />
        <div className="why-grid">
          {why.items.map((w, i) => {
            const Icon = ICONS[w.icon] ?? Cloud;
            return (
              <InView key={w.title} delay={(i % 3) * 0.08} className="why-item">
                <span className="why-icon"><Icon size={24} strokeWidth={1.8} /></span>
                <h3>{w.title}</h3>
                <p>{w.text}</p>
              </InView>
            );
          })}
        </div>
      </div>
    </section>
  );
}
