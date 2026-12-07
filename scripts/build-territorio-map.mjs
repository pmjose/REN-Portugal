// Builds public/data/territorio-mapa.json: DGT's classified areas (ZEC, ZPE and protected areas), ICNF's burnt areas of
// 2017 and 2025 and REN's gas transmission pipelines mapped in OpenStreetMap, projected like the RNT map
// (scripts/build-rnt-map.mjs) so the pages can draw them over its outline and lines.
// Data: DGT, CC BY 4.0; ICNF; © OpenStreetMap contributors, ODbL 1.0.
// Usage: node scripts/build-territorio-map.mjs                  fetch everything
//        node scripts/build-territorio-map.mjs --gas osm.json   take the pipelines from a saved Overpass response
import { readFileSync, writeFileSync } from 'node:fs';
import { feature } from 'topojson-client';
import { geoArea, geoMercator } from 'd3-geo';

const W = 420;
const H = 720;
const YEARS = [2017, 2025];
const UA = { 'User-Agent': 'REN-Insights-map-build' };
const args = process.argv.slice(2);
const gasFile = args.includes('--gas') ? args[args.indexOf('--gas') + 1] : null;

// The same projection as the RNT map: Mercator fitted to mainland Portugal on a portrait frame.
const topo = JSON.parse(readFileSync(new URL('../node_modules/world-atlas/countries-50m.json', import.meta.url), 'utf8'));
const pt = feature(topo, topo.objects.countries).features.find(f => f.properties.name === 'Portugal');
const polys = pt.geometry.type === 'MultiPolygon' ? pt.geometry.coordinates : [pt.geometry.coordinates];
const mainland = polys.map(coordinates => ({ type: 'Feature', properties: {}, geometry: { type: 'Polygon', coordinates } })).sort((a, b) => geoArea(b) - geoArea(a))[0];
const projection = geoMercator().fitExtent([[18, 14], [W - 18, H - 14]], mainland);

// Douglas–Peucker on projected points, as in the RNT map.
function simplify(pts, tol) {
  if (pts.length < 3) return pts;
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
// A closed ring starts and ends on the same point, which leaves Douglas–Peucker no base line: split it at the point
// farthest from the start and simplify the two halves.
function simplifyRing(pts, tol) {
  if (pts.length < 4) return pts;
  const [x0, y0] = pts[0];
  let far = 1;
  for (let i = 1; i < pts.length - 1; i += 1) if (Math.hypot(pts[i][0] - x0, pts[i][1] - y0) > Math.hypot(pts[far][0] - x0, pts[far][1] - y0)) far = i;
  return [...simplify(pts.slice(0, far + 1), tol), ...simplify(pts.slice(far), tol).slice(1)];
}
const area2 = pts => Math.abs(pts.reduce((s, [x, y], i) => { const [x2, y2] = pts[(i + 1) % pts.length]; return s + x * y2 - x2 * y; }, 0)) / 2;
const ring = pts => `M${pts.map(([x, y]) => `${x.toFixed(1)},${y.toFixed(1)}`).join('L')}Z`;

// A polygon layer as one path: each ring projected and simplified; rings under a quarter of a square pixel are dropped.
function polygons(features, tol = 0.5, minArea = 0.25) {
  let d = '', rings = 0;
  for (const f of features) {
    const g = f.geometry;
    if (!g) continue;
    const parts = g.type === 'Polygon' ? [g.coordinates] : g.type === 'MultiPolygon' ? g.coordinates : [];
    for (const poly of parts) for (const r of poly) {
      const pts = simplifyRing(r.map(c => projection(c)), tol);
      if (pts.length < 3 || area2(pts) < minArea) continue;
      d += ring(pts);
      rings += 1;
    }
  }
  return { d, rings };
}

async function json(url, init = {}) {
  for (let attempt = 0; attempt < 5; attempt += 1) {
    const res = await fetch(url, { ...init, headers: { ...UA, ...(init.headers ?? {}) } }).catch(e => ({ ok: false, statusText: String(e) }));
    if (res.ok) {
      const text = await res.text();
      if (text.trimStart().startsWith('{')) return JSON.parse(text);
    }
    console.error(`${url.slice(0, 90)}: ${res.status ?? ''} ${res.statusText ?? ''}, retrying`);
    await new Promise(r => setTimeout(r, 20000 * (attempt + 1)));
  }
  throw new Error(`no answer from ${url}`);
}

async function dgt(collection) {
  const out = [];
  for (let offset = 0; ; offset += 200) {
    const page = await json(`https://ogcapi.dgterritorio.gov.pt/collections/${collection}/items?f=json&limit=200&offset=${offset}`);
    out.push(...page.features);
    if (page.features.length < 200) return out;
  }
}

// ICNF's WFS 1.0.0 answers in longitude, latitude for EPSG:4326 (2.0.0 would swap the axes).
const icnf = year => json(`https://si.icnf.pt/geoserverplinia/BDG/areas_ardidas/wfs?service=WFS&version=1.0.0&request=GetFeature&typeName=BDG:ardida_${year}&outputFormat=application/json&srsName=EPSG:4326&maxFeatures=20000`)
  .then(j => j.features);

const QUERY = `[out:json][timeout:240];area["ISO3166-1"="PT"]["admin_level"="2"]->.pt;way["man_made"="pipeline"]["substance"~"gas"](area.pt);out tags geom;`;
const osm = gasFile ? JSON.parse(readFileSync(gasFile, 'utf8'))
  : await json('https://overpass-api.de/api/interpreter', { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: `data=${encodeURIComponent(QUERY)}` });
const pipes = osm.elements.filter(e => e.type === 'way' && e.geometry && (e.tags?.operator === 'REN' || e.tags?.usage === 'transmission'));
const gasodutos = pipes.map(e => simplify(e.geometry.map(p => projection([p.lon, p.lat])), 0.45))
  .map(pts => `M${pts.map(([x, y]) => `${x.toFixed(1)},${y.toFixed(1)}`).join('L')}`).join('');

const classes = [['ZEC', 'srup_zec'], ['ZPE', 'srup_zpe'], ['Área protegida', 'srup_areas_protegidas']];
const areas = [];
for (const [classe, collection] of classes) {
  const feats = await dgt(collection);
  const { d, rings } = polygons(feats);
  areas.push({ classe, d, n: feats.length, aneis: rings });
}
const ardidas = [];
for (const ano of YEARS) {
  const feats = await icnf(ano);
  const { d, rings } = polygons(feats, 0.4, 0.15);
  ardidas.push({ ano, d, n: feats.length, aneis: rings });
}

const out = {
  w: W, h: H, areas, ardidas, gasodutos, n_gasodutos: pipes.length,
  // The projection's scale and translation, so the portal can place a longitude and latitude on the map:
  // x = x0 + k·λ, y = y0 − k·ln tan(π/4 + φ/2), with λ and φ in radians.
  proj: { k: projection.scale(), x: projection.translate()[0], y: projection.translate()[1] },
  fontes: [
    { nome: 'DGT, servidões e restrições de utilidade pública', licenca: 'CC BY 4.0', url: 'https://ogcapi.dgterritorio.gov.pt/collections' },
    { nome: 'ICNF, áreas ardidas', licenca: 'dados abertos', url: 'https://si.icnf.pt/geoserverplinia/BDG/areas_ardidas/wfs?service=WFS&request=GetCapabilities' },
    { nome: '© OpenStreetMap contributors', licenca: 'ODbL 1.0', url: 'https://www.openstreetmap.org/copyright' },
  ],
  obtido_em: new Date().toISOString().slice(0, 10),
};
writeFileSync('public/data/territorio-mapa.json', JSON.stringify(out));
console.log(`territorio-mapa.json: ${areas.map(a => `${a.classe} ${a.n} (${a.aneis} rings)`).join(', ')}; ${ardidas.map(a => `${a.ano} ${a.n} burnt areas (${a.aneis} rings)`).join(', ')}; ${pipes.length} pipelines; ${(JSON.stringify(out).length / 1024).toFixed(0)} kB`);
