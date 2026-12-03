import { motion } from 'framer-motion';
import { EASE } from '../../lib/ease';

// The official REN logo (ren.pt/media/yoictzhh/logo.svg), paths unaltered; split only so its parts can animate.
// The all-white variant matches the official white logo (ren.pt/media/rqddbyxk/logo-white.svg), same shapes.
const LIME = 'M95.7496 13.8935L82.3965 0.539062V27.2466L95.7496 13.8935Z';
const SKY = 'M109.104 27.2464V0.537598L95.75 13.8933L109.103 27.2464H109.104Z';
const LETTERS = [
  'M0 0.541504H12.9569C18.7486 0.541504 21.5808 3.54185 21.5808 8.08249C21.5808 11.5415 19.8723 14.7903 14.9571 15.4579L21.9133 26.7063H16.2057L9.62403 15.5814H4.8324V26.7063H0V0.541504ZM4.8324 11H13.3735C15.8732 11 16.7484 9.41513 16.7484 8.08249C16.7484 6.70781 15.8732 5.12547 13.3735 5.12547H4.8324V11Z',
  'M25.7783 0.541504H45.8583V5.12547H30.6107V11H41.2336V15.5814H30.6107V22.1223H45.8583V26.7063H25.7783V0.541504Z',
  'M55.7474 10.9261V26.7062H50.5596V0L68.6725 16.3216V0.541463H73.8603V27.2477L55.7474 10.9261Z',
];

type Props = {
  white?: boolean;
  /** When it turns true the logo assembles: the triangles close in, then the letters rise. */
  play?: boolean;
  height?: number;
  className?: string;
};

export default function RenLogo({ white = false, play = true, height = 28, className }: Props) {
  const ink = white ? '#FFFFFF' : '#1F2C5C';
  const shown = { opacity: 1, x: 0, y: 0 };
  return (
    <svg className={className} width={(height * 110) / 28} height={height} viewBox="0 0 110 28" fill="none" role="img" aria-label="REN — Redes Energéticas Nacionais">
      <motion.path d={LIME} fill={white ? '#FFFFFF' : '#B7D43D'} initial={{ opacity: 0, x: -12 }} animate={play ? shown : undefined} transition={{ duration: 0.8, ease: EASE }} />
      <motion.path d={SKY} fill={white ? '#FFFFFF' : '#63C5F0'} initial={{ opacity: 0, x: 12 }} animate={play ? shown : undefined} transition={{ duration: 0.8, ease: EASE }} />
      {LETTERS.map((d, i) => (
        <motion.path key={i} d={d} fill={ink} initial={{ opacity: 0, y: 7 }} animate={play ? shown : undefined} transition={{ duration: 0.7, delay: 0.3 + i * 0.08, ease: EASE }} />
      ))}
    </svg>
  );
}
