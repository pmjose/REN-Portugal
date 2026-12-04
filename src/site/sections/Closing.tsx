import { ArrowRight, ArrowUp, CalendarCheck } from 'lucide-react';
import { InView } from '../ui/motion';
import { closing } from '../content';
import { portalHref } from '../../lib/route';

/** The closing statement on a deep navy stage, with the next step. */
export default function Closing() {
  return (
    <section className="section closing" id="proximo-passo" data-nav="dark">
      <div className="closing-mark" aria-hidden>
        <svg viewBox="0 0 33 33">
          <path d="M16.3088 16.4873L0.30957 0.56189V32.4111L16.3088 16.4873Z" fill="#B7D43D" />
          <path d="M32.3093 32.4113V0.560547L16.3086 16.4875L32.3078 32.4113H32.3093Z" fill="#63C5F0" />
        </svg>
      </div>
      <div className="container closing-inner">
        <InView>
          <h2 className="display-2 closing-title">
            <span>{closing.line1}</span>
            <span className="grad-text">{closing.line2}</span>
          </h2>
        </InView>

        <InView delay={0.15} className="closing-card-wrap">
          <div className="closing-card">
            <div className="closing-card-head">
              <span className="icon-badge"><CalendarCheck size={22} /></span>
              <div>
                <div className="closing-kicker">{closing.nextTitle}</div>
                <p className="closing-next">{closing.nextText}</p>
              </div>
            </div>
            <ol className="closing-agenda">
              {closing.agenda.map((a, i) => <li key={a}><span>{String(i + 1).padStart(2, '0')}</span>{a}</li>)}
            </ol>
          </div>
        </InView>

        <InView delay={0.25} className="closing-portal">
          <a className="btn btn-lime" href={portalHref()}>{closing.portal}<ArrowRight size={18} /></a>
          <p>{closing.portalNote}</p>
        </InView>

        <a className="closing-top" href="#topo"><ArrowUp size={16} />{closing.top}</a>
      </div>
    </section>
  );
}
