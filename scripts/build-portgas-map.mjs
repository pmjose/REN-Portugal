// Builds public/data/portgas-mapa.json: the 29 concelhos of REN Portgás's concession, with their official boundaries
// (Carta Administrativa Oficial de Portugal, CAOP 2025, from the Direção-Geral do Território's OGC API), projected and
// simplified for the map on the Distribuição page. The values for each concelho come from REN Portgás and are joined by
// name on the page; the area (ha) comes with the boundaries.
// Usage: node scripts/build-portgas-map.mjs                       fetch the three districts from the DGT API and build
//        node scripts/build-portgas-map.mjs --from caop.geojson   build from a saved FeatureCollection of the concelhos
import { readFileSync, writeFileSync } from 'node:fs';
import { geoMercator } from 'd3-geo';

const W = 420;
const H = 520;
const API = 'https://ogcapi.dgterritorio.gov.pt/collections/municipios/items';
const args = process.argv.slice(2);
const from = args.includes('--from') ? args[args.indexOf('--from') + 1] : null;
const save = args.includes('--save') ? args[args.indexOf('--save') + 1] : null;

// The concelhos REN Portgás lists on its concession page (portgas.pt): 15 in Porto, 8 in Braga, 6 in Viana do Castelo.
const CONCELHOS = {
  Porto: ['Felgueiras', 'Gondomar', 'Lousada', 'Maia', 'Matosinhos', 'Paços de Ferreira', 'Paredes', 'Penafiel', 'Porto', 'Póvoa de Varzim',
    'Santo Tirso', 'Trofa', 'Valongo', 'Vila do Conde', 'Vila Nova de Gaia'],
  Braga: ['Barcelos', 'Braga', 'Esposende', 'Fafe', 'Guimarães', 'Vila Nova de Famalicão', 'Vila Verde', 'Vizela'],
  'Viana do Castelo': ['Caminha', 'Paredes de Coura', 'Ponte de Lima', 'Valença', 'Viana do Castelo', 'Vila Nova de Cerveira'],
};

async function fetchDistrict(d) {
  const url = `${API}?f=json&limit=100&distrito_ilha=${encodeURIComponent(d)}`;
  const res = await fetch(url, { headers: { 'User-Agent': 'REN-Insights-map-build' } });
  if (!res.ok) throw new Error(`DGT: ${url} answered ${res.status} ${res.statusText}`);
  return (await res.json()).features;
}

const all = from ? JSON.parse(readFileSync(from, 'utf8')).features : (await Promise.all(Object.keys(CONCELHOS).map(fetchDistrict))).flat();
const features = Object.entries(CONCELHOS).flatMap(([d, names]) => names.map(n => {
  const f = all.find(x => x.properties.municipio === n && x.properties.distrito_ilha === d);
  if (!f) throw new Error(`CAOP: no concelho ${n} in ${d}`);
  return f;
}));
if (save) writeFileSync(save, JSON.stringify({ type: 'FeatureCollection', features }));

const polys = f => (f.geometry.type === 'MultiPolygon' ? f.geometry.coordinates : [f.geometry.coordinates]);
const projection = geoMercator().fitExtent([[12, 12], [W - 12, H - 12]], { type: 'MultiPoint', coordinates: features.flatMap(f => polys(f).flat(2)) });

// Douglas–Peucker on projected points: drop vertices that change the drawing by less than a fraction of a pixel.
function simplify(pts, tol) {
  if (pts.length < 4) return pts;
  const keep = new Uint8Array(pts.length);
  keep[0] = keep[pts.length - 1] = 1;
  const stack = [[0, pts.length - 1]];
  while (stack.length) {
    const [a, b] = stack.pop();
    const [ax, ay] = pts[a], [bx, by] = pts[b];
    const dx = bx - ax, dy = by - ay, len = Math.hypot(dx, dy) || 1;
    let far = -1, dmax = tol;
    for (let i = a + 1; i < b; i += 1) {
      const d = Math.abs(dy * pts[i][0] - dx * pts[i][1] + bx * ay - by * ax) / len;
      if (d > dmax) { dmax = d; far = i; }
    }
    if (far > 0) { keep[far] = 1; stack.push([a, far], [far, b]); }
  }
  return pts.filter((_, i) => keep[i]);
}
const ringPath = pts => `M${pts.slice(0, -1).map(([x, y]) => `${x.toFixed(1)},${y.toFixed(1)}`).join('L')}Z`;

let points = 0;
const concelhos = features.map(f => {
  const rings = polys(f).flat();
  const d = rings.map(ring => {
    // A closed ring simplifies as two halves, so its first and last vertices stay put; rings that shrink below a
    // triangle (islets under a pixel) are left out.
    const pts = ring.map(p => projection(p));
    const mid = Math.floor(pts.length / 2);
    const s = simplify(pts.slice(0, mid + 1), 0.35).concat(simplify(pts.slice(mid), 0.35).slice(1));
    if (s.length < 4) return '';
    points += s.length;
    return ringPath(s);
  }).join('');
  // The label goes at the mean of the largest outer ring's vertices.
  const big = polys(f).map(p => p[0]).sort((a, b) => b.length - a.length)[0];
  const [x, y] = projection([big.reduce((s, p) => s + p[0], 0) / big.length, big.reduce((s, p) => s + p[1], 0) / big.length]);
  const p = f.properties;
  return { nome: p.municipio, distrito: p.distrito_ilha, dtmn: p.dtmn, area_ha: p.area_ha, d, x: +x.toFixed(1), y: +y.toFixed(1) };
}).sort((a, b) => a.nome.localeCompare(b.nome, 'pt'));

const out = {
  w: W, h: H, concelhos,
  fonte: { nome: 'Carta Administrativa Oficial de Portugal (CAOP 2025), Direção-Geral do Território', url: 'https://ogcapi.dgterritorio.gov.pt/collections/municipios', obtido_em: new Date().toISOString().slice(0, 10) },
};
writeFileSync('public/data/portgas-mapa.json', JSON.stringify(out));
console.log(`portgas-mapa.json: ${concelhos.length} concelhos (${points} points), ${(JSON.stringify(out).length / 1024).toFixed(0)} kB`);
