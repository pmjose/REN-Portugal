// Builds public/data/gas-mapa.json: REN's gas transmission pipelines as mapped in OpenStreetMap in mainland Portugal,
// projected and simplified for the map on the Gestão do sistema de gás page, over the Natural Earth outline, with the
// network's four entry and exit points (Sines, Campo Maior, Valença do Minho, Carriço) placed at the ends of the pipelines
// OpenStreetMap names after them.
// Data: © OpenStreetMap contributors, ODbL 1.0 (openstreetmap.org/copyright). Outline: Natural Earth, public domain.
// Usage: node scripts/build-gas-map.mjs                 fetch from the Overpass API and build
//        node scripts/build-gas-map.mjs --from osm.json --server URL  build from a saved Overpass response (saved with
//        --save), naming the server it came from
import { readFileSync, writeFileSync } from 'node:fs';
import { feature } from 'topojson-client';
import { geoArea, geoMercator, geoPath } from 'd3-geo';

const W = 420;
const H = 720;
const args = process.argv.slice(2);
const from = args.includes('--from') ? args[args.indexOf('--from') + 1] : null;
const save = args.includes('--save') ? args[args.indexOf('--save') + 1] : null;
const server = args.includes('--server') ? args[args.indexOf('--server') + 1] : null;

const QUERY = `[out:json][timeout:180];
area["ISO3166-1"="PT"]["admin_level"="2"]->.pt;
(way["man_made"="pipeline"]["substance"~"gas"](area.pt);way["man_made"="pipeline"]["type"="gas"](area.pt););
out geom tags;`;

async function overpass() {
  const hosts = ['https://overpass-api.de/api/interpreter', 'https://overpass.kumi.systems/api/interpreter'];
  for (const url of hosts) {
    const res = await fetch(url, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded', 'User-Agent': 'REN-Insights-map-build' }, body: `data=${encodeURIComponent(QUERY)}` }).catch(e => ({ ok: false, statusText: String(e) }));
    if (res.ok) return { json: await res.json(), url };
    console.error(`overpass: ${url} answered ${res.status ?? ''} ${res.statusText}`);
  }
  throw new Error('no Overpass server answered');
}

const { json: osm, url: source } = from ? { json: JSON.parse(readFileSync(from, 'utf8')), url: server ?? `file ${from}` } : await overpass();
if (save) writeFileSync(save, JSON.stringify(osm));

// The outline and the projection: the same Mercator fit as the electricity map, so the two maps read alike.
const topo = JSON.parse(readFileSync(new URL('../node_modules/world-atlas/countries-50m.json', import.meta.url), 'utf8'));
const countries = feature(topo, topo.objects.countries).features;
const pt = countries.find(f => f.properties.name === 'Portugal');
const es = countries.find(f => f.properties.name === 'Spain');
const polys = pt.geometry.type === 'MultiPolygon' ? pt.geometry.coordinates : [pt.geometry.coordinates];
const mainland = polys.map(coordinates => ({ type: 'Feature', properties: {}, geometry: { type: 'Polygon', coordinates } })).sort((a, b) => geoArea(b) - geoArea(a))[0];
const projection = geoMercator().fitExtent([[18, 14], [W - 18, H - 14]], mainland);
projection.clipExtent([[0, 0], [W, H]]);
const outline = geoPath(projection).digits(1);

const inMainland = ([lon, lat]) => lon > -9.6 && lon < -6.1 && lat > 36.9 && lat < 42.2;

// Douglas–Peucker on projected points: drop vertices that change the drawing by less than a fraction of a pixel.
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
function haversine(a, b) {
  const r = Math.PI / 180, dLat = (b.lat - a.lat) * r, dLon = (b.lon - a.lon) * r;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * r) * Math.cos(b.lat * r) * Math.sin(dLon / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(h));
}
const km = geom => geom.reduce((s, p, i) => (i ? s + haversine(geom[i - 1], p) : 0), 0);

// REN's pipelines: the ways OpenStreetMap gives to operator REN (transmission and facility branches).
const ren = osm.elements.filter(e => e.type === 'way' && e.geometry && e.tags?.operator === 'REN');
const paths = [];
let routeKm = 0, points = 0;
for (const el of ren) {
  const geom = el.geometry.filter(p => inMainland([p.lon, p.lat]));
  if (geom.length < 2) continue;
  const pts = simplify(geom.map(p => projection([p.lon, p.lat])), 0.45);
  paths.push(toPath(pts));
  routeKm += km(geom);
  points += pts.length;
}

// The entry and exit points, at the end of the pipelines named after them: the southern end of Sines–Setúbal (the LNG
// terminal), the eastern end of Campo Maior–Leiria (the border with Spain), the northern end of Tui–Valença do Minho
// and the shared end of the Bidoeira–Carriço and Carriço–Leirosa branches (the storage).
const named = re => ren.filter(w => re.test(w.tags.name ?? '')).flatMap(w => w.geometry);
const pick = (id, nome, pts, score) => {
  if (!pts.length) throw new Error(`no OpenStreetMap pipeline for ${nome}`);
  const p = pts.reduce((a, b) => (score(b) > score(a) ? b : a));
  const [x, y] = projection([p.lon, p.lat]);
  return { id, nome, x: +x.toFixed(1), y: +y.toFixed(1) };
};
const carricoEnds = ren.filter(w => /Bidoeira - Carriço/.test(w.tags.name ?? '')).map(w => w.geometry[w.geometry.length - 1]);
const pontos = [
  pick('sines', 'Terminal de GNL de Sines', named(/Sines - Setúbal/), p => -p.lat),
  pick('campo-maior', 'Campo Maior', named(/Campo Maior - Leiria/), p => p.lon),
  pick('valenca', 'Valença do Minho', named(/Valença do Minho/), p => p.lat),
  pick('carrico', 'Armazenamento do Carriço', carricoEnds, () => 0),
];

const out = {
  w: W, h: H,
  portugal: outline(mainland),
  espanha: outline(es),
  // km_tracado is route length along the mapped ways; REN publishes 1 375 km of pipeline.
  gasodutos: { d: paths.join(''), tracos: paths.length, km_tracado: Math.round(routeKm) },
  pontos,
  fonte: { nome: '© OpenStreetMap contributors', licenca: 'ODbL 1.0', url: 'https://www.openstreetmap.org/copyright', obtido_em: new Date().toISOString().slice(0, 10), servidor: source },
};
writeFileSync('public/data/gas-mapa.json', JSON.stringify(out));
console.log(`gas-mapa.json: ${paths.length} pipeline ways (${points} points), ${Math.round(routeKm)} km of route, ${pontos.length} points, ${(JSON.stringify(out).length / 1024).toFixed(0)} kB`);
