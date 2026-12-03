import { Fragment, type ReactNode } from 'react';
import { motion } from 'framer-motion';
import { EASE } from '../../lib/ease';

/** Words that come into focus one after another, Apple keynote style. Screen readers get the plain sentence. */
export function Words({ text, play, delay = 0, stagger = 0.07 }: { text: string; play: boolean; delay?: number; stagger?: number }) {
  const words = text.split(' ');
  return (
    <>
      <span className="sr-only">{text}</span>
      {words.map((w, i) => (
        <Fragment key={i}>
          <motion.span
            aria-hidden
            style={{ display: 'inline-block' }}
            initial={{ opacity: 0, y: '0.35em', filter: 'blur(12px)' }}
            animate={play ? { opacity: 1, y: 0, filter: 'blur(0px)' } : undefined}
            transition={{ duration: 1, delay: delay + i * stagger, ease: EASE }}
          >
            {w}
          </motion.span>
          {i < words.length - 1 ? ' ' : null}
        </Fragment>
      ))}
    </>
  );
}

/** Rises into place the first time it scrolls into view. */
export function InView({ children, delay = 0, y = 28, className }: { children: ReactNode; delay?: number; y?: number; className?: string }) {
  return (
    <motion.div
      className={className}
      initial={{ opacity: 0, y, filter: 'blur(8px)' }}
      whileInView={{ opacity: 1, y: 0, filter: 'blur(0px)' }}
      viewport={{ once: true, amount: 0.2 }}
      transition={{ duration: 0.9, delay, ease: EASE }}
    >
      {children}
    </motion.div>
  );
}

/** Eyebrow, title and lead that open every section. */
export function SectionHead({ eyebrow, title, lead, center = false }: { eyebrow: string; title: string; lead?: string; center?: boolean }) {
  return (
    <div className={`section-head${center ? ' is-center' : ''}`}>
      <InView><div className="eyebrow">{eyebrow}</div></InView>
      <InView delay={0.08}><h2 className="display-2">{title}</h2></InView>
      {lead && <InView delay={0.16}><p className="lead">{lead}</p></InView>}
    </div>
  );
}
