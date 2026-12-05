// Builds public/data/rnt-mapa.json: the 150, 220 and 400 kV lines and substations mapped in OpenStreetMap in mainland
// Portugal, projected and simplified for the map on the Rede de transporte page, over the Natural Earth outline.
// Data: © OpenStreetMap contributors, ODbL 1.0 (openstreetmap.org/copyright). Outline: Natural Earth, public domain.
// Usage: node scripts/build-rnt-map.mjs                 fetch from the Overpass API and build
//        node scripts/build-rnt-map.mjs --from osm.json  build from a saved Overpass response (saved with --save)
import { readFileSync, writeFileSync } from 'node:fs';
import { feature } from 'topojson-client';
import { geoArea, geoMercator, geoPath } from 'd3-geo';

const W = 420;
const H = 720;
const KV = [400, 220, 150];
const args = process.argv.slice(2);
const from = args.includes('--from') ? args[args.indexOf('--from') + 1] : null;
const save = args.includes('--save') ? args[args.indexOf('--save') + 1] : null;

const QUERY = `[out:json][timeout:240];
area["ISO3166-1"="PT"]["admin_level"="2"]->.pt;
way["power"="line"]["voltage"~"(^|;)(150000|220000|400000)(;|$)"](area.pt);
out tags geom;
(node["power"="substation"]["voltage"~"(^|;)(150000|220000|400000)(;|$)"](area.pt);
 way["power"="substation"]["voltage"~"(^|;)(150000|220000|400000)(;|$)"](area.pt););
out tags center;`;

async function overpass() {
  const hosts = ['https://overpass-api.de/api/interpreter', 'https://overpass.kumi.systems/api/interpreter'];
  for (const url of hosts) {
    const res = await fetch(url, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded', 'User-Agent': 'REN-Insights-map-build' }, body: `data=${encodeURIComponent(QUERY)}` }).catch(e => ({ ok: false, statusText: String(e) }));
    if (res.ok) return { json: await res.json(), url };
    console.error(`overpass: ${url} answered ${res.status ?? ''} ${res.statusText}`);
  }
  throw new Error('no Overpass server answered');
}

const { json: osm, url: source } = from ? { json: JSON.parse(readFileSync(from, 'utf8')), url: `file ${from}` } : await overpass();
if (save) writeFileSync(save, JSON.stringify(osm));

// The outline and the projection: the same Mercator fit as the story page's map, on a portrait frame.
const topo = JSON.parse(readFileSync(new URL('../node_modules/world-atlas/countries-50m.json', import.meta.url), 'utf8'));
const countries = feature(topo, topo.objects.countries).features;
const pt = countries.find(f => f.properties.name === 'Portugal');
const es = countries.find(f => f.properties.name === 'Spain');
const polys = pt.geometry.type === 'MultiPolygon' ? pt.geometry.coordinates : [pt.geometry.coordinates];
const mainland = polys.map(coordinates => ({ type: 'Feature', properties: {}, geometry: { type: 'Polygon', coordinates } })).sort((a, b) => geoArea(b) - geoArea(a))[0];
const projection = geoMercator().fitExtent([[18, 14], [W - 18, H - 14]], mainland);
projection.clipExtent([[0, 0], [W, H]]);
const outline = geoPath(projection).digits(1);

// Mainland only (the islands have no line of 150 kV or more), and the highest voltage of a multi-voltage line.
const inMainland = ([lon, lat]) => lon > -9.6 && lon < -6.1 && lat > 36.9 && lat < 42.2;
const kvOf = tags => Math.max(...String(tags.voltage ?? '').split(';').map(v => Math.round(Number(v) / 1000)).filter(v => KV.includes(v)));

// Douglas–Peucker on projected points: drop towers that change the drawing by less than a fraction of a pixel.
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
const toPath = pts => `M${pts.map(([x, y]) => `${x.toFixed(1)},${y.toFixed(1)}`).join('L')}`;
const km = geom => geom.reduce((s, p, i) => (i ? s + haversine(geom[i - 1], p) : 0), 0);
function haversine(a, b) {
  const r = Math.PI / 180, dLat = (b.lat - a.lat) * r, dLon = (b.lon - a.lon) * r;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * r) * Math.cos(b.lat * r) * Math.sin(dLon / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(h));
}

const lines = Object.fromEntries(KV.map(k => [k, []]));
const routeKm = Object.fromEntries(KV.map(k => [k, 0]));
let ways = 0, points = 0;
for (const el of osm.elements.filter(e => e.type === 'way' && e.tags?.power === 'line' && e.geometry)) {
  const kv = kvOf(el.tags);
  if (!Number.isFinite(kv)) continue;
  const geom = el.geometry.filter(p => inMainland([p.lon, p.lat]));
  if (geom.length < 2) continue;
  const pts = simplify(geom.map(p => projection([p.lon, p.lat])), 0.45);
  lines[kv].push(toPath(pts));
  routeKm[kv] += km(geom);
  ways += 1;
  points += pts.length;
}

const substations = osm.elements
  .filter(e => e.tags?.power === 'substation')
  .map(e => ({ lon: e.lon ?? e.center?.lon, lat: e.lat ?? e.center?.lat, kv: kvOf(e.tags), nome: e.tags.name ?? null }))
  .filter(s => s.lon != null && Number.isFinite(s.kv) && inMainland([s.lon, s.lat]))
  .map(s => { const [x, y] = projection([s.lon, s.lat]); return { x: +x.toFixed(1), y: +y.toFixed(1), kv: s.kv, nome: s.nome }; })
  .sort((a, b) => b.kv - a.kv);

const out = {
  w: W, h: H,
  portugal: outline(mainland),
  espanha: outline(es),
  // km_tracado is route length along the mapped ways, not REN's circuit length (a double-circuit line is one way).
  linhas: KV.map(kv => ({ kv, d: lines[kv].join(''), tracos: lines[kv].length, km_tracado: Math.round(routeKm[kv]) })),
  subestacoes: substations,
  fonte: { nome: '© OpenStreetMap contributors', licenca: 'ODbL 1.0', url: 'https://www.openstreetmap.org/copyright', obtido_em: new Date().toISOString().slice(0, 10), servidor: source },
};
writeFileSync('public/data/rnt-mapa.json', JSON.stringify(out));
console.log(`rnt-mapa.json: ${ways} line ways (${points} points), ${substations.length} substations, ${KV.map(k => `${k} kV ${out.linhas.find(l => l.kv === k).km_tracado} km of route`).join(', ')}, ${(JSON.stringify(out).length / 1024).toFixed(0)} kB`);
