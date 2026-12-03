import { motion, useScroll, useTransform } from 'framer-motion';
import { ArrowDown, ArrowRight } from 'lucide-react';
import { useRef } from 'react';
import PortugalMap from './PortugalMap';
import { Words } from '../ui/motion';
import { hero } from '../content';
import { EASE } from '../../lib/ease';

export default function Hero({ play }: { play: boolean }) {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ['start start', 'end start'] });
  // Gentle parallax as the hero scrolls away: the copy drifts up faster than the map, and both soften.
  const copyY = useTransform(scrollYProgress, [0, 1], [0, -90]);
  const mapY = useTransform(scrollYProgress, [0, 1], [0, -30]);
  const fade = useTransform(scrollYProgress, [0, 0.75], [1, 0]);

  return (
    <section className="hero" id="topo" ref={ref}>
      <div className="aurora" aria-hidden>
        <span className="aurora-blob is-lime" />
        <span className="aurora-blob is-sky" />
        <span className="aurora-blob is-navy" />
      </div>
      <div className="hero-grid" aria-hidden />

      <div className="container hero-inner">
        <motion.div className="hero-copy" style={{ y: copyY, opacity: fade }}>
          <motion.div
            className="eyebrow-pill glass"
            initial={{ opacity: 0, y: 12 }}
            animate={play ? { opacity: 1, y: 0 } : undefined}
            transition={{ duration: 0.8, delay: 0.15, ease: EASE }}
          >
            <span>{hero.eyebrowPre}</span>
            <img src="brand/snowflake-logo.svg" alt="Snowflake" className="eyebrow-sf" />
            <span>{hero.eyebrowPost}</span>
          </motion.div>

          <h1 className="display-1">
            <span className="hero-line"><Words text={hero.line1} play={play} delay={0.25} /></span>
            <motion.span
              className="hero-line grad-text"
              initial={{ opacity: 0, clipPath: 'inset(0 100% 0 0)', filter: 'blur(10px)' }}
              animate={play ? { opacity: 1, clipPath: 'inset(0 0% 0 0)', filter: 'blur(0px)' } : undefined}
              transition={{ duration: 1.3, delay: 0.75, ease: EASE }}
            >
              {hero.line2}
            </motion.span>
          </h1>

          <motion.p
            className="lead hero-lead"
            initial={{ opacity: 0, y: 16 }}
            animate={play ? { opacity: 1, y: 0 } : undefined}
            transition={{ duration: 1, delay: 1.05, ease: EASE }}
          >
            {hero.lead}
          </motion.p>

          <motion.div
            className="hero-cta"
            initial={{ opacity: 0, y: 16 }}
            animate={play ? { opacity: 1, y: 0 } : undefined}
            transition={{ duration: 1, delay: 1.25, ease: EASE }}
          >
            <a className="btn btn-primary" href="#beneficios">{hero.primary}<ArrowRight size={18} /></a>
            <a className="btn btn-glass glass" href="#plataforma">{hero.secondary}</a>
          </motion.div>
        </motion.div>

        <motion.div
          className="hero-visual"
          style={{ y: mapY }}
          initial={{ opacity: 0, scale: 0.96 }}
          animate={play ? { opacity: 1, scale: 1 } : undefined}
          transition={{ duration: 1.4, delay: 0.35, ease: EASE }}
        >
          <PortugalMap play={play} />
        </motion.div>
      </div>

      <motion.a
        className="scroll-cue"
        href="#contexto"
        initial={{ opacity: 0 }}
        animate={play ? { opacity: 1 } : undefined}
        transition={{ delay: 2.2, duration: 1 }}
        aria-label={hero.scroll}
      >
        <span>{hero.scroll}</span>
        <ArrowDown size={15} />
      </motion.a>
    </section>
  );
}
