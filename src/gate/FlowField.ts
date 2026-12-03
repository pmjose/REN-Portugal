import { createNoise3D } from './noise';
import { markGeometry, samplePoint } from '../lib/mark';
import { clamp01, easeInOutCubic, smoothstep } from '../lib/ease';

type Phase = 'flow' | 'morph' | 'burst' | 'done';
type RGB = [number, number, number];

const ICE: RGB = [206, 222, 255];
const WARM: RGB = [255, 244, 228];
const LIME: RGB = [183, 212, 61];
const SKY: RGB = [99, 197, 240];
const LEVELS = 4;

const rgba = (c: RGB, a: number) => `rgba(${c[0]},${c[1]},${c[2]},${a.toFixed(3)})`;
const mix = (a: RGB, b: RGB, t: number): RGB => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t].map(Math.round) as RGB;
const frac = (v: number) => v - Math.floor(v);

// Stroke colours per brightness level, built once.
const FLOW_ICE = Array.from({ length: LEVELS }, (_, l) => rgba(ICE, ((l + 0.5) / LEVELS) * 0.5));
const FLOW_WARM = Array.from({ length: LEVELS }, (_, l) => rgba(WARM, ((l + 0.5) / LEVELS) * 0.85));
const MORPH = [LIME, SKY].map(c => Array.from({ length: LEVELS }, (_, l) => rgba(mix(ICE, c, l / (LEVELS - 1)), 0.82)));
const BURST = [LIME, SKY];

/**
 * The gate's light field. Particles drift along a slowly changing noise field and swirl around the pointer; on
 * unlock they stream into the two triangles of the mark (morph), then fly outward as the page opens (burst).
 * Trails come from fading the previous frame instead of clearing it.
 */
export class FlowField {
  private readonly canvas: HTMLCanvasElement;
  private readonly ctx: CanvasRenderingContext2D;
  private readonly noise = createNoise3D(2026);
  private readonly reduce: boolean;
  private dpr = 1;
  private cssW = 0;
  private cssH = 0;
  private w = 0;
  private h = 0;
  private n = 0;
  private x = new Float32Array(0);
  private y = new Float32Array(0);
  private ox = new Float32Array(0);
  private oy = new Float32Array(0);
  private vx = new Float32Array(0);
  private vy = new Float32Array(0);
  private life = new Float32Array(0);
  private span = new Float32Array(0);
  private seed = new Float32Array(0);
  private ux = new Float32Array(0);
  private uy = new Float32Array(0);
  private sx = new Float32Array(0);
  private sy = new Float32Array(0);
  private kx = new Float32Array(0);
  private ky = new Float32Array(0);
  private tx = new Float32Array(0);
  private ty = new Float32Array(0);
  private prog = new Float32Array(0);
  private phase: Phase = 'flow';
  private phaseT = 0;
  /** Wall-clock start of the morph or burst: they follow real time even when frames drop. */
  private phaseStart = 0;
  private t = 0;
  private intro = 0;
  private last = 0;
  private raf = 0;
  private running = false;
  private px = -1e6;
  private py = -1e6;

  constructor(canvas: HTMLCanvasElement, reduce: boolean) {
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('Canvas 2D is not available');
    this.canvas = canvas;
    this.ctx = ctx;
    this.reduce = reduce;
    this.resize();
    addEventListener('resize', this.resize);
    addEventListener('pointermove', this.onPointer, { passive: true });
    document.documentElement.addEventListener('pointerleave', this.onLeave);
    document.addEventListener('visibilitychange', this.onVisibility);
  }

  start() {
    if (this.running || this.phase === 'done') return;
    this.running = true;
    this.last = performance.now();
    this.raf = requestAnimationFrame(this.frame);
  }

  stop() {
    this.running = false;
    cancelAnimationFrame(this.raf);
  }

  destroy() {
    this.stop();
    removeEventListener('resize', this.resize);
    removeEventListener('pointermove', this.onPointer);
    document.documentElement.removeEventListener('pointerleave', this.onLeave);
    document.removeEventListener('visibilitychange', this.onVisibility);
  }

  /** Streams every particle into its place in the mark along a curved path; all arrive within about 1.3 s. */
  morph() {
    if (this.phase !== 'flow') return;
    const g = markGeometry(this.cssW, this.cssH);
    const d = this.dpr;
    for (let i = 0; i < this.n; i++) {
      const tx = (g.cx + this.ux[i] * g.half) * d;
      const ty = (g.cy + this.uy[i] * g.half) * d;
      const sx = this.x[i], sy = this.y[i];
      const dx = tx - sx, dy = ty - sy;
      const len = Math.hypot(dx, dy) || 1;
      // The two triangles' particles bend in opposite directions, so they arrive as two counter-rotating streams.
      const bend = len * (0.18 + this.seed[i] * 0.32) * (i & 1 ? 1 : -1);
      this.tx[i] = tx; this.ty[i] = ty;
      this.sx[i] = sx; this.sy[i] = sy;
      this.kx[i] = (sx + tx) / 2 + (-dy / len) * bend;
      this.ky[i] = (sy + ty) / 2 + (dx / len) * bend;
      this.prog[i] = 0;
    }
    this.phase = 'morph';
    this.phaseT = 0;
    this.phaseStart = performance.now();
  }

  /** Throws the particles outward from the meeting point of the triangles and fades them out. */
  burst() {
    if (this.phase === 'burst' || this.phase === 'done') return;
    const g = markGeometry(this.cssW, this.cssH);
    const cx = g.cx * this.dpr, cy = g.cy * this.dpr, d = this.dpr;
    for (let i = 0; i < this.n; i++) {
      const dx = this.x[i] - cx, dy = this.y[i] - cy;
      const len = Math.hypot(dx, dy) || 1;
      const speed = (420 + this.seed[i] * 1100) * d;
      this.vx[i] = (dx / len) * speed + (Math.random() - 0.5) * 140 * d;
      this.vy[i] = (dy / len) * speed + (Math.random() - 0.5) * 140 * d;
      this.ox[i] = this.x[i]; this.oy[i] = this.y[i];
    }
    this.phase = 'burst';
    this.phaseT = 0;
    this.phaseStart = performance.now();
  }

  private alloc(n: number) {
    this.n = n;
    const f = () => new Float32Array(n);
    this.x = f(); this.y = f(); this.ox = f(); this.oy = f(); this.vx = f(); this.vy = f();
    this.life = f(); this.span = f(); this.seed = f(); this.ux = f(); this.uy = f();
    this.sx = f(); this.sy = f(); this.kx = f(); this.ky = f(); this.tx = f(); this.ty = f(); this.prog = f();
    for (let i = 0; i < n; i++) {
      this.seed[i] = Math.random();
      this.span[i] = 4 + Math.random() * 6;
      this.life[i] = Math.random() * this.span[i];
      this.spawn(i);
      const [u, v] = samplePoint((i & 1) as 0 | 1);
      this.ux[i] = u; this.uy[i] = v;
    }
  }

  private spawn(i: number) {
    this.x[i] = this.ox[i] = Math.random() * this.w;
    this.y[i] = this.oy[i] = Math.random() * this.h;
    this.vx[i] = this.vy[i] = 0;
  }

  private resize = () => {
    const dpr = Math.min(window.devicePixelRatio || 1, 1.75);
    const cw = window.innerWidth, ch = window.innerHeight;
    this.dpr = dpr;
    this.cssW = cw; this.cssH = ch;
    this.w = Math.max(1, Math.floor(cw * dpr));
    this.h = Math.max(1, Math.floor(ch * dpr));
    this.canvas.width = this.w;
    this.canvas.height = this.h;
    this.canvas.style.width = `${cw}px`;
    this.canvas.style.height = `${ch}px`;
    if (this.phase !== 'flow') return;
    const want = Math.round(Math.min(4200, Math.max(1100, (cw * ch) / 340)) * (this.reduce ? 0.5 : 1));
    if (this.n === 0 || Math.abs(want - this.n) > this.n * 0.15) this.alloc(want);
    else for (let i = 0; i < this.n; i++) if (this.x[i] > this.w || this.y[i] > this.h) { this.spawn(i); this.life[i] = 0; }
  };

  private onPointer = (e: PointerEvent) => { this.px = e.clientX * this.dpr; this.py = e.clientY * this.dpr; };
  private onLeave = () => { this.px = -1e6; this.py = -1e6; };
  private onVisibility = () => { if (document.hidden) this.stop(); else this.start(); };

  private frame = (now: number) => {
    if (!this.running) return;
    const real = Math.min(0.1, (now - this.last) / 1000);
    const dt = Math.min(0.05, real);
    this.last = now;
    const pace = this.reduce ? 0.35 : 1;
    this.t += dt * pace;
    // The drift may slow down when frames drop; the morph and burst keep to the reveal's real-time schedule.
    this.phaseT = this.phase === 'flow' ? this.phaseT + dt : (now - this.phaseStart) / 1000;
    this.intro = Math.min(1, this.intro + dt / 1.8);

    const ctx = this.ctx;
    ctx.globalCompositeOperation = 'destination-out';
    ctx.fillStyle = this.phase === 'flow' ? 'rgba(0,0,0,0.075)' : this.phase === 'morph' ? 'rgba(0,0,0,0.15)' : 'rgba(0,0,0,0.2)';
    ctx.fillRect(0, 0, this.w, this.h);
    ctx.globalCompositeOperation = 'lighter';
    ctx.lineCap = 'round';

    if (this.phase === 'flow') { this.stepFlow(dt * pace); this.drawFlow(); }
    else if (this.phase === 'morph') { this.stepMorph(); this.drawMorph(); }
    else if (this.phase === 'burst') this.stepBurst(real);

    if (this.running) this.raf = requestAnimationFrame(this.frame);
  };

  private stepFlow(dt: number) {
    const d = this.dpr;
    const freq = 0.0016 / d;
    const z = this.t * 0.07;
    const base = 62 * d;
    const R = 170 * d, R2 = R * R;
    const k = Math.min(1, dt * 3);
    for (let i = 0; i < this.n; i++) {
      const x = this.x[i], y = this.y[i];
      this.ox[i] = x; this.oy[i] = y;
      // Mostly laminar left-to-right current that bends with the noise: a river of light rather than a storm.
      const a = -0.12 + this.noise(x * freq, y * freq, z) * 1.6;
      const sp = base * (0.55 + this.seed[i] * 0.9);
      let tvx = Math.cos(a) * sp, tvy = Math.sin(a) * sp;
      const dx = x - this.px, dy = y - this.py, d2 = dx * dx + dy * dy;
      if (d2 < R2) {
        const dist = Math.sqrt(d2) || 1;
        const f = (1 - dist / R) * (1 - dist / R);
        tvx += ((-dy / dist) * 340 + (dx / dist) * 160) * f * d;
        tvy += ((dx / dist) * 340 + (dy / dist) * 160) * f * d;
      }
      this.vx[i] += (tvx - this.vx[i]) * k;
      this.vy[i] += (tvy - this.vy[i]) * k;
      this.x[i] = x + this.vx[i] * dt;
      this.y[i] = y + this.vy[i] * dt;
      this.life[i] += dt;
      if (this.life[i] > this.span[i] || this.x[i] < -30 || this.x[i] > this.w + 30 || this.y[i] < -30 || this.y[i] > this.h + 30) {
        this.spawn(i);
        this.life[i] = 0;
      }
    }
  }

  private drawFlow() {
    const ctx = this.ctx, d = this.dpr;
    const ice: Path2D[] = [], warm: Path2D[] = [];
    for (let l = 0; l < LEVELS; l++) { ice.push(new Path2D()); warm.push(new Path2D()); }
    for (let i = 0; i < this.n; i++) {
      const life = this.life[i], span = this.span[i];
      const a = Math.min(1, life / 0.9) * Math.min(1, (span - life) / 1.2) * this.intro;
      if (a <= 0.03) continue;
      const l = Math.min(LEVELS - 1, (a * LEVELS) | 0);
      const p = this.seed[i] > 0.93 ? warm[l] : ice[l];
      p.moveTo(this.ox[i], this.oy[i]);
      p.lineTo(this.x[i], this.y[i]);
    }
    for (let l = 0; l < LEVELS; l++) {
      ctx.strokeStyle = FLOW_ICE[l]; ctx.lineWidth = 1.0 * d; ctx.stroke(ice[l]);
      ctx.strokeStyle = FLOW_WARM[l]; ctx.lineWidth = 1.8 * d; ctx.stroke(warm[l]);
    }
  }

  private stepMorph() {
    const T = this.phaseT, d = this.dpr;
    for (let i = 0; i < this.n; i++) {
      this.ox[i] = this.x[i]; this.oy[i] = this.y[i];
      const s = this.seed[i];
      const delay = frac(s * 7.13) * 0.25;
      const dur = 0.9 + frac(s * 3.7) * 0.15;
      const p = clamp01((T - delay) / dur);
      this.prog[i] = p;
      if (p < 1) {
        const e = easeInOutCubic(p), a = 1 - e;
        this.x[i] = a * a * this.sx[i] + 2 * a * e * this.kx[i] + e * e * this.tx[i];
        this.y[i] = a * a * this.sy[i] + 2 * a * e * this.ky[i] + e * e * this.ty[i];
      } else {
        // Settled: a faint shimmer keeps the shape alive until the solid mark covers it.
        this.x[i] = this.tx[i] + Math.sin(this.t * 6 + s * 40) * 0.6 * d;
        this.y[i] = this.ty[i] + Math.cos(this.t * 5.3 + s * 31) * 0.6 * d;
      }
    }
  }

  private drawMorph() {
    const ctx = this.ctx, d = this.dpr;
    const paths = [0, 1].map(() => Array.from({ length: LEVELS }, () => new Path2D()));
    for (let i = 0; i < this.n; i++) {
      const l = Math.min(LEVELS - 1, (smoothstep(0.2, 0.95, this.prog[i]) * LEVELS) | 0);
      const p = paths[i & 1][l];
      p.moveTo(this.ox[i], this.oy[i]);
      p.lineTo(this.x[i], this.y[i]);
    }
    ctx.lineWidth = 1.35 * d;
    for (let g = 0; g < 2; g++) for (let l = 0; l < LEVELS; l++) { ctx.strokeStyle = MORPH[g][l]; ctx.stroke(paths[g][l]); }
  }

  private stepBurst(dt: number) {
    const drag = Math.exp(-dt * 1.8);
    const paths = [new Path2D(), new Path2D()];
    for (let i = 0; i < this.n; i++) {
      this.ox[i] = this.x[i]; this.oy[i] = this.y[i];
      this.vx[i] *= drag; this.vy[i] *= drag;
      this.x[i] += this.vx[i] * dt;
      this.y[i] += this.vy[i] * dt;
      const p = paths[i & 1];
      p.moveTo(this.ox[i], this.oy[i]);
      p.lineTo(this.x[i], this.y[i]);
    }
    const ctx = this.ctx;
    const fade = 0.85 * (1 - smoothstep(0.05, 1.0, this.phaseT));
    ctx.lineWidth = 1.4 * this.dpr;
    for (let g = 0; g < 2; g++) { ctx.strokeStyle = rgba(BURST[g], fade); ctx.stroke(paths[g]); }
    if (this.phaseT > 1.2) {
      this.phase = 'done';
      this.stop();
      ctx.globalCompositeOperation = 'source-over';
      ctx.clearRect(0, 0, this.w, this.h);
    }
  }
}
