import { useEffect, useRef, type RefObject } from 'react';
import type { FlowField } from '../gate/FlowField';
import { LIME, SKY, markGeometry } from '../lib/mark';
import { clamp01, easeInCubic, easeInOutCubic, easeOutCubic, prefersReducedMotion, smoothstep } from '../lib/ease';

type Props = {
  engine: RefObject<FlowField | null>;
  /** Applies a clip-path (and opacity) to the page underneath; '' removes the clip. */
  paint: (clip: string, opacity?: number) => void;
  /** The page's own opening (logo and headline) should start now. */
  onIntro: () => void;
  /** The transition is over: the gate can go. */
  onDone: () => void;
};

// Timeline, in seconds from the moment the code is accepted.
const T = {
  morph: 0.1,      // particles start streaming into the mark
  markIn: 1.3,     // the solid mark fades in over the particles
  markFade: 0.35,
  light: 1.95,     // light opens between the triangles (the page appears there) and the particles burst
  lightDur: 0.45,
  zoom: 2.25,      // the mark rushes toward the camera
  zoomDur: 1.0,
  doors: 3.05,     // the triangles part like doors
  doorsDur: 0.8,
  intro: 3.1,
  done: 3.9,
};

/** Half-angle of the light shafts when they first burst out (they widen to 45 degrees). */
const THETA0 = (6 * Math.PI) / 180;

/**
 * The cinematic hand-over from the gate to the page. The two triangles of the mark (official colours) sit in one
 * full-screen SVG; the page underneath is clipped to the hexagon between them, so as the mark grows and parts, the
 * page is revealed exactly through the gap.
 */
export default function Reveal({ engine, paint, onIntro, onDone }: Props) {
  const svg = useRef<SVGSVGElement>(null);
  const left = useRef<SVGPolygonElement>(null);
  const right = useRef<SVGPolygonElement>(null);
  const bloom = useRef<HTMLDivElement>(null);
  const beam = useRef<HTMLDivElement>(null);
  const cb = useRef({ paint, onIntro, onDone });
  useEffect(() => { cb.current = { paint, onIntro, onDone }; }, [paint, onIntro, onDone]);

  useEffect(() => {
    const W = window.innerWidth, H = window.innerHeight;
    const g = markGeometry(W, H);
    const reduce = prefersReducedMotion();
    const sMax = (Math.hypot(W, H) * 1.15) / g.half;
    const reach = Math.max(g.cy, H - g.cy) + 80;
    const t0 = performance.now();
    let raf = 0;
    let morphed = false, burst = false, intro = false;

    const pts = (...p: number[]) => {
      let s = '';
      for (let i = 0; i < p.length; i += 2) s += `${p[i].toFixed(1)},${p[i + 1].toFixed(1)} `;
      return s;
    };

    // Reduced motion: a calm 0.6 s crossfade instead of the film.
    const calm = (now: number) => {
      const p = clamp01((now - t0) / 600);
      if (!intro) { cb.current.onIntro(); intro = true; }
      cb.current.paint('', p);
      if (p >= 1) { cb.current.paint(''); cb.current.onDone(); return; }
      raf = requestAnimationFrame(calm);
    };

    const film = (now: number) => {
      const t = (now - t0) / 1000;
      if (!morphed && t >= T.morph) { engine.current?.morph(); morphed = true; }
      if (!burst && t >= T.light) { engine.current?.burst(); burst = true; }
      if (!intro && t >= T.intro) { cb.current.onIntro(); intro = true; }

      const markOpacity = smoothstep(T.markIn, T.markIn + T.markFade, t);
      const k = easeOutCubic(clamp01((t - T.light) / T.lightDur));
      const zp = clamp01((t - T.zoom) / T.zoomDur);
      const zoom = easeInCubic(zp);
      const s = Math.pow(sMax, zoom);
      const A = g.half * s;
      const d = easeInOutCubic(clamp01((t - T.doors) / T.doorsDur)) * (W / 2 + 60);
      const { cx, cy } = g;

      left.current?.setAttribute('points', pts(cx - d - A, cy - A, cx - d - A, cy + A, cx - d, cy));
      right.current?.setAttribute('points', pts(cx + d + A, cy - A, cx + d + A, cy + A, cx + d, cy));
      if (svg.current) {
        svg.current.style.opacity = String(markOpacity);
        svg.current.style.filter = t < T.zoom ? 'drop-shadow(0 0 26px rgba(225,240,255,0.38))' : 'none';
      }

      // The page shows through two shafts of light that burst up and down from the meeting point. They start
      // narrow and widen during the zoom until they match the triangles' 45-degree edges exactly (done at 75% of
      // the zoom, before the doors move), so when the triangles part like doors the page fills the screen with no
      // sliver of the dark gate along their edges.
      const theta = THETA0 + (Math.PI / 4 - THETA0) * easeInOutCubic(clamp01(zp / 0.75));
      const L = k * Math.max(reach, A);
      const w = L * Math.tan(theta);
      cb.current.paint(`polygon(${[
        [cx - d - w, cy - L], [cx + d + w, cy - L], [cx + d, cy],
        [cx + d + w, cy + L], [cx - d - w, cy + L], [cx - d, cy],
      ].map(([x, y]) => `${x.toFixed(1)}px ${y.toFixed(1)}px`).join(', ')})`);

      if (bloom.current) {
        const glow = smoothstep(T.markIn, T.markIn + 0.4, t) * 0.5 + Math.sin(clamp01((t - T.light + 0.05) / 0.7) * Math.PI) * 0.6;
        bloom.current.style.opacity = String(Math.max(0, glow * (1 - zoom)));
        bloom.current.style.transform = `translate(-50%, -50%) scale(${(1 + k * 0.8) * Math.min(s, 6)})`;
      }
      if (beam.current) {
        beam.current.style.opacity = String(k * (1 - smoothstep(0, 0.7, zp)) * 0.95);
        beam.current.style.transform = `translateX(-50%) scaleY(${k})`;
      }

      if (t >= T.done) { cb.current.paint(''); cb.current.onDone(); return; }
      raf = requestAnimationFrame(film);
    };

    raf = requestAnimationFrame(reduce ? calm : film);
    return () => cancelAnimationFrame(raf);
  }, [engine]);

  const W = window.innerWidth, H = window.innerHeight;
  const g = markGeometry(W, H);

  return (
    <div className="reveal" aria-hidden>
      <div ref={beam} className="reveal-beam" style={{ left: g.cx, width: g.half * 0.9 }} />
      <div ref={bloom} className="reveal-bloom" style={{ left: g.cx, top: g.cy, width: g.half * 5, height: g.half * 5 }} />
      <svg ref={svg} className="reveal-svg" width={W} height={H} viewBox={`0 0 ${W} ${H}`} style={{ opacity: 0 }}>
        <polygon ref={left} fill={LIME} points={`${g.cx - g.half},${g.cy - g.half} ${g.cx - g.half},${g.cy + g.half} ${g.cx},${g.cy}`} />
        <polygon ref={right} fill={SKY} points={`${g.cx + g.half},${g.cy - g.half} ${g.cx + g.half},${g.cy + g.half} ${g.cx},${g.cy}`} />
      </svg>
    </div>
  );
}
