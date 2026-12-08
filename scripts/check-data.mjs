// Consistency checks on the exported data. Fails (exit 1) if anything on the Visão geral pages could contradict itself,
// REN's published figures, or the rules for AI text. Run after scripts/export.mjs (which calls it), or on its own.
import { readFileSync } from 'node:fs';

const doc = JSON.parse(readFileSync('public/data/visao-geral.json', 'utf8'));
const cowork = JSON.parse(readFileSync('public/data/cowork.json', 'utf8'));
const fails = [];
const check = (ok, msg) => { if (!ok) fails.push(msg); };
const near = (a, b, tol) => a != null && b != null && Math.abs(a - b) <= tol;
const sum = xs => xs.reduce((s, x) => s + (x ?? 0), 0);

// ---------- Against REN's published statistics ----------
for (const v of doc.mes.verificacao) check(v.ok, `REN check failed: ${v.nome} published ${v.publicado}, computed ${v.calculado}`);

// ---------- Shares add up ----------
for (const scope of ['hoje', 'mes']) {
  const f = doc[scope].factos;
  const t = f.renovavel_pct_abastecimento + f.nao_renovavel_pct_abastecimento + f.saldo_importador_pct_abastecimento;
  check(near(t, 100, 0.25), `${scope}: renewable + non-renewable + net import shares = ${t}`);
}
{
  const f = doc.ano.factos;
  const parts = f.eolica_pct_abastecimento + f.hidrica_pct_abastecimento + f.solar_pct_abastecimento + f.biomassa_pct_abastecimento;
  check(near(parts, f.renovavel_pct_abastecimento, 0.35), `ano: renewable parts ${parts} vs renewable ${f.renovavel_pct_abastecimento}`);
}
{
  const o = doc.mes.origem_gas;
  check(near(sum(o.map(x => x.pct)), 100, 0.2), `mes: gas origin shares add to ${sum(o.map(x => x.pct))}`);
  check(doc.mes.factos.gas_origem_principal === o[0].origem && doc.mes.factos.gas_origem_principal_pct === o[0].pct, 'mes: main gas origin fact does not match the origin chart');
}

// ---------- Every chart lands on the KPI printed above it ----------
const h = doc.hoje, hf = h.factos;
check(doc.meta.dia === hf.dia, 'meta.dia differs from the Hoje facts');
// REN publishes the gas day later than the electricity day: the gas day may lag the portal's day by one, never more, and
// the Cockpit's gas KPIs are of the gas day.
const lag = (Date.parse(doc.meta.dia) - Date.parse(doc.meta.dia_gas)) / 864e5;
check(lag === 0 || lag === 1, `the gas day ${doc.meta.dia_gas} is ${lag} days behind the portal's day ${doc.meta.dia}`);
check(hf.gas_dia === doc.meta.dia_gas, 'the Hoje gas facts are not of the gas day');
const lastReal = [...h.previsao].reverse().find(p => p.real != null);
check(lastReal?.d === hf.dia && lastReal.real === hf.consumo_gwh, `Hoje: forecast chart ends on ${lastReal?.d}=${lastReal?.real}, KPI says ${hf.dia}=${hf.consumo_gwh}`);
const firstPrev = h.previsao.find(p => p.prev != null);
check(firstPrev?.d === hf.dia_precos && firstPrev.prev === hf.previsao_consumo_gwh, 'Hoje: first forecast point differs from the forecast fact');
const ptPts = h.precos.map(p => p.pt).filter(x => x != null);
check(near(sum(ptPts) / ptPts.length, hf.preco_medio_eur_mwh, 0.01), `Hoje: price curve averages ${(sum(ptPts) / ptPts.length).toFixed(2)}, KPI says ${hf.preco_medio_eur_mwh}`);
check(near(Math.max(...ptPts), hf.preco_maximo_eur_mwh, 0.001), 'Hoje: price curve max differs from the KPI');
const mixGwh = sum(h.mix.map(p => p.consumo)) / 4 / 1000;
check(Math.abs(mixGwh / hf.consumo_gwh - 1) < 0.02, `Hoje: quarter-hour consumption sums to ${mixGwh.toFixed(1)} GWh vs ${hf.consumo_gwh}`);
check(h.mix.length === 96 || h.mix.length === 92 || h.mix.length === 100, `Hoje: mix has ${h.mix.length} quarter-hours`);
const lastGas = h.gas[h.gas.length - 1];
check(lastGas.d === hf.gas_dia && lastGas.gnl_pct === hf.gnl_existencias_pct && lastGas.consumo === hf.gas_consumo_gwh && lastGas.cobertura === hf.gnl_dias_cobertura,
  'Hoje: gas chart last day differs from the gas KPIs');
const pk = h.previsao.filter(p => p.prev != null && p.d >= hf.dia_precos).slice(0, 14).reduce((a, b) => (b.prev > a.prev ? b : a));
check(pk.prev === hf.pico_previsto_14d_gwh, 'Hoje: forecast peak differs from the peak fact');

const m = doc.mes, mf = m.factos;
const daysInMonth = new Date(Date.UTC(+mf.mes.slice(0, 4), +mf.mes.slice(5, 7), 0)).getUTCDate();
check(m.dias.length === daysInMonth, `Mês: ${m.dias.length} days for a ${daysInMonth}-day month`);
check(Math.abs(sum(m.dias.map(d => d.consumo)) / mf.consumo_gwh - 1) < 0.015, `Mês: daily consumption sums to ${sum(m.dias.map(d => d.consumo))} vs monthly ${mf.consumo_gwh}`);
for (const s of m.fontes) {
  const key = { 'Hídrica': 'hidrica_gwh', 'Eólica': 'eolica_gwh', 'Solar': 'solar_gwh', 'Biomassa': 'biomassa_gwh', 'Gás natural': 'gas_natural_gwh' }[s.fonte];
  if (key) check(s.atual === mf[key], `Mês: source chart ${s.fonte}=${s.atual} vs fact ${mf[key]}`);
}
const best = m.fontes.filter(s => ['Hídrica', 'Eólica', 'Solar', 'Biomassa'].includes(s.fonte)).map(s => ({ f: s.fonte, v: +(100 * (s.atual / s.anterior - 1)).toFixed(1) })).sort((a, b) => b.v - a.v)[0];
check(best.f === mf.fonte_maior_crescimento && best.v === mf.fonte_maior_crescimento_var_pct, `Mês: fastest-growing source is ${best.f} ${best.v}, fact says ${mf.fonte_maior_crescimento} ${mf.fonte_maior_crescimento_var_pct}`);

const a = doc.ano, af = a.factos;
check(near(sum(a.meses.map(x => x.consumo)), af.consumo_gwh, 0.5), 'Ano: monthly consumption does not add up to the year-to-date KPI');
check(a.projecao.total_gwh === af.projecao_gwh && a.projecao.var_pct === af.projecao_var_pct, 'Ano: projection chart differs from the projection fact');
const lastCap = a.potencia[a.potencia.length - 1];
check(lastCap.solar === af.potencia_solar_mw && lastCap.total === af.potencia_total_mw, 'Ano: capacity chart last month differs from the capacity KPIs');
const maxRen = Math.max(...a.meses.map(x => x.renovavel_pct));
check(maxRen === af.maior_renovavel_mensal_pct_abastecimento && a.meses.filter(x => x.renovavel_pct === maxRen).length === af.meses_maior_renovavel_n, 'Ano: best renewable month(s) differ from the chart');

// ---------- Nulls are gaps, never zeros: the KPI facts must exist ----------
const kpis = {
  hoje: ['consumo_gwh', 'renovavel_pct_abastecimento', 'saldo_importador_pct_abastecimento', 'preco_medio_eur_mwh', 'gas_consumo_gwh', 'gnl_existencias_pct', 'gnl_dias_cobertura', 'carrico_pct', 'previsao_consumo_gwh'],
  mes: ['consumo_gwh', 'consumo_var_pct', 'consumo_var_corrigida_pct', 'renovavel_pct_abastecimento', 'preco_medio_eur_mwh', 'separacao_mercado_pct', 'consumo_gas_var_pct'],
  ano: ['consumo_gwh', 'consumo_var_pct', 'renovavel_pct_abastecimento', 'projecao_gwh', 'potencia_solar_aumento_mw', 'potencia_total_mw'],
};
for (const [scope, keys] of Object.entries(kpis)) for (const k of keys) check(doc[scope].factos[k] != null, `${scope}: KPI fact ${k} is missing`);

// ---------- AI text: grounded numbers, European Portuguese, no vendor names ----------
const BR = ['equipe', 'registro', 'usuário', 'usuario', 'você', 'voce', 'controle', 'planejamento', 'arquivo', 'tela', 'cadastro', 'gerenciamento', 'alta demanda', 'ao vivo', 'roteiro', 'time de', 'otimizar'];
const PRE_AO90 = ['electricidade', 'eléctric', 'acção', 'acções', 'objectivo', 'colectiv', 'efectiv', 'direcção', 'óptim'];
const VENDORS = ['SAP', 'AWS', 'Azure', 'Google', 'Oracle', 'Microsoft', 'Databricks', 'Teradata', 'Amazon'];
const words = (txt, list) => list.filter(w => new RegExp(`(^|[^\\p{L}])${w}`, 'iu').test(txt));
const vendors = txt => VENDORS.filter(v => new RegExp(`\\b${v}\\b`).test(txt));

function factValues(facts) {
  const vals = new Set();
  const add = x => vals.add(Math.round(Math.abs(+x) * 100) / 100);
  const walk = x => {
    if (x == null || typeof x === 'boolean') return;
    if (typeof x === 'number') return add(x);
    if (typeof x === 'string') {
      const d = x.match(/^(\d{4})-(\d{2})-(\d{2})/);
      if (d) d.slice(1).forEach(add);
      (x.match(/\d+(?:[.,]\d+)?/g) ?? []).forEach(n => add(n.replace(',', '.')));
      return;
    }
    if (Array.isArray(x)) return x.forEach(walk);
    for (const [k, v] of Object.entries(x)) { (k.match(/\d+/g) ?? []).forEach(add); walk(v); }
  };
  walk(facts);
  return vals;
}
// A number not in the facts, or written with a zero at the end (84,20 for 84,2)
const ungrounded = (txt, facts) => {
  const vals = factValues(facts);
  // ... or with 4 or more digits and no thousands space (4254 for 4 254), unless it is a year: 1990 to 2099, or a fact
  // whose name ends in _ano (the oldest substations, 1951), as REN_UNGROUNDED does.
  const years = new Set(Object.entries(facts ?? {}).filter(([k, v]) => (k === 'ano' || k.endsWith('_ano')) && typeof v === 'number').map(([, v]) => String(v)));
  const unspaced = t => /^\d{4,}(,|$)/.test(t) && !/^(199\d|20\d\d)$/.test(t) && !years.has(t);
  return (txt.match(/\d{1,3}(?: \d{3})+(?:,\d+)?|\d+(?:,\d+)?/g) ?? []).filter(t => !vals.has(Math.round(+t.replace(/ /g, '').replace(',', '.') * 100) / 100) || /,\d*0$/.test(t) || unspaced(t));
};
// Our calculations (facts named _calculado or _calculada) written in a text that never says they are calculated.
const unlabelled = (txt, facts) => {
  if (/calcul|cálculo/i.test(txt)) return [];
  const calc = new Set(Object.entries(facts ?? {}).filter(([k, v]) => k.includes('calculad') && typeof v === 'number').map(([, v]) => Math.round(Math.abs(v) * 100) / 100));
  return (txt.match(/\d{1,3}(?: \d{3})+(?:,\d+)?|\d+(?:,\d+)?/g) ?? []).filter(t => calc.has(Math.round(+t.replace(/ /g, '').replace(',', '.') * 100) / 100));
};
// A number written with MWh or GWh must come from a fact with that unit in its name (55 490,4 MWh is not 55 490,4 GWh).
const unitSlips = (txt, facts) => {
  const by = { mwh: new Set(), gwh: new Set() };
  for (const [k, v] of Object.entries(facts ?? {})) if (typeof v === 'number') for (const u of ['mwh', 'gwh']) if (k.endsWith(`_${u}`)) by[u].add(Math.round(v * 100) / 100);
  return [...txt.matchAll(/(\d{1,3}(?: \d{3})*(?:,\d+)?)\s*(MWh|GWh)\b/g)].filter(([, n, u]) => {
    const x = Math.round(+n.replace(/ /g, '').replace(',', '.') * 100) / 100;
    const other = u === 'MWh' ? by.gwh : by.mwh;
    return other.has(x) && !(u === 'MWh' ? by.mwh : by.gwh).has(x);
  }).map(m => m[0]);
};
const lint = (where, txt) => {
  const br = words(txt, BR), old = words(txt, PRE_AO90), v = vendors(txt);
  check(!br.length, `${where}: Brazilian-Portuguese word(s) ${br.join(', ')}`);
  check(!old.length, `${where}: pre-1990 spelling ${old.join(', ')}`);
  check(!v.length, `${where}: vendor name(s) ${v.join(', ')}`);
  check(!/\bEUR\b/.test(txt), `${where}: writes EUR instead of €`);
};

for (const scope of ['hoje', 'mes', 'ano']) {
  const b = doc[scope].briefing?.texto;
  check(b && b.titulo && Array.isArray(b.pontos) && b.pontos.length === 3 && b.a_acompanhar, `${scope}: brief is missing or incomplete`);
  if (!b?.titulo) continue;
  const txt = [b.titulo, ...b.pontos, b.a_acompanhar].join(' ');
  const bad = ungrounded(txt, doc[scope].factos);
  check(!bad.length, `${scope}: brief numbers not in its facts: ${bad.join(', ')}`);
  lint(`${scope} brief`, txt);
}

// ---------- Agents and alerts ----------
const AGENTS = new Set(doc.agentes.map(g => g.id));
const AUTONOMY = new Set(['automático', 'aprovação', 'aconselhamento']);
check(doc.agentes.length === 5, `expected 5 agents, found ${doc.agentes.length}`);
for (const g of doc.agentes) check(AUTONOMY.has(g.autonomia) && g.guarda && g.sistema, `agent ${g.id}: autonomy, guardrail or system missing`);
check(doc.agentes.filter(g => g.autonomia === 'automático').every(g => ['PREVISAO', 'REPORTE'].includes(g.id)), 'only the forecasting and reporting agents may be automatic');
const open = doc.alertas.filter(x => x.aberto);
check(open.length >= 1, 'no open alerts');
check(hf.alertas_abertos === open.length, `Hoje fact says ${hf.alertas_abertos} open alerts, the queue has ${open.length}`);
check(hf.alertas_abertos_alta === open.filter(x => x.severidade === 'alta').length, 'Hoje: high-severity open alert count differs from the queue');
for (const x of doc.alertas) {
  check(AGENTS.has(x.agente), `alert ${x.id}: unknown agent ${x.agente}`);
  check(['alta', 'média', 'baixa'].includes(x.severidade), `alert ${x.id}: severity ${x.severidade}`);
  check(AUTONOMY.has(x.autonomia), `alert ${x.id}: autonomy ${x.autonomia}`);
  check(Array.isArray(x.traco) && x.traco.map(t => t.fase).join(',') === 'Observar,Raciocinar,Decidir,Agir,Verificar', `alert ${x.id}: trace phases ${x.traco?.map(t => t.fase)}`);
  check(x.titulo && x.resumo && x.acao && x.verificacao && x.sistema, `alert ${x.id}: text missing`);
  check(x.aberto ? x.encerrado_em == null : x.encerrado_em != null, `alert ${x.id}: open/closed state inconsistent`);
  lint(`alert ${x.id}`, [x.titulo, x.resumo, x.acao, x.verificacao, x.porque ?? ''].join(' '));
}
for (const x of open) {
  check(x.porque, `open alert ${x.id}: no AI explanation`);
  if (x.porque) {
    const bad = ungrounded(x.porque, { titulo: x.titulo, resumo: x.resumo, acao: x.acao, evidencia: x.evidencia });
    check(!bad.length, `open alert ${x.id}: AI explanation numbers not in the alert: ${bad.join(', ')}`);
  }
}

// ---------- Eletricidade and Gás: one file per area, each page with its facts, reading and recorded questions ----------
const AREAS = {
  operacao: ['operacao-eletrica', ['balanco-diario', 'balanco-mensal', 'consumo', 'regimes']],
  mercado: ['mercado-eletrico', ['precos', 'interligacoes', 'servicos-sistema']],
  rede: ['rede-transporte', ['ativos', 'qualidade', 'incidentes', 'capacidade']],
  gas: ['sistema-gas', ['balanco-diario', 'balanco-mensal', 'consumo', 'mercado']],
  gnl: ['terminal-gnl', ['navios', 'existencias', 'cisternas']],
  armazenamento: ['armazenamento', ['existencias', 'injecao-extracao', 'cavidades']],
  distribuicao: ['distribuicao', ['clientes', 'rede', 'contadores', 'emergencia']],
  'gases-renovaveis': ['gases-renovaveis', ['hidrogenio', 'biometano', 'qualidade']],
  investimento: ['investimento', ['realizado', 'pdirt', 'pdirg', 'licenciamento']],
  ativos: ['ativos', ['idade', 'falhas', 'vegetacao']],
  territorio: ['territorio', ['areas-protegidas', 'incendios', 'clima']],
  financas: ['financas', ['resultados', 'base-ativos', 'divida']],
  internacional: ['internacional', ['transemel', 'electrogas', 'cahora-bassa']],
  sustentabilidade: ['sustentabilidade', ['emissoes', 'metano', 'energia-agua', 'indicadores']],
  pessoas: ['pessoas', ['colaboradores', 'formacao', 'seguranca']],
  telecom: ['telecom', ['rede']],
  compras: ['compras', ['despesa', 'fornecedores', 'contratos']],
  regulacao: ['regulacao', ['proveitos', 'tarifas', 'reporte']],
  'garantias-origem': ['garantias-origem', ['emissao', 'transferencias', 'cancelamentos']],
};
const area = {};
let readings = 0;
for (const [name, [route, tabs]] of Object.entries(AREAS)) {
  const d = (area[name] = JSON.parse(readFileSync(`public/data/${name}.json`, 'utf8')));
  check(d.meta?.dia === doc.meta.dia, `${name}: day ${d.meta?.dia} differs from the Visão geral day ${doc.meta.dia}`);
  for (const v of d.verificacao ?? []) check(v.ok, `${name}: check failed: ${v.nome} published ${v.publicado}, computed ${v.calculado}`);
  for (const t of tabs) {
    const p = d.paginas?.[t];
    check(p, `${route}/${t}: page missing`);
    if (!p) continue;
    const r = p.leitura;
    check(r?.titulo && Array.isArray(r.pontos) && r.pontos.length >= 1 && r.pontos.length <= 3, `${route}/${t}: reading missing (withheld or not written)`);
    if (r?.titulo) {
      readings += 1;
      const txt = [r.titulo, ...r.pontos].join(' ');
      const bad = ungrounded(txt, p.factos);
      check(!bad.length, `${route}/${t}: reading numbers not in its facts: ${bad.join(', ')}`);
      const slips = unitSlips(txt, p.factos);
      check(!slips.length, `${route}/${t}: reading writes a figure with the wrong unit: ${slips.join(', ')}`);
      const ours = unlabelled(txt, p.factos);
      check(!ours.length, `${route}/${t}: reading gives our calculation as a plain figure: ${ours.join(', ')}`);
      lint(`${route}/${t} reading`, txt);
    }
    check(cowork.routes[`${route}/${t}`]?.length >= 2, `no question set for ${route}/${t}`);
  }
}

// Operação: every KPI lands on the chart or table beside it.
{
  const o = area.operacao, P = o.paginas;
  const day = o.dias[o.dias.length - 1], dl = day.l, df = P['balanco-diario'].factos;
  check(day.d === o.meta.dia, `Balanço diário: table ends on ${day.d}, meta says ${o.meta.dia}`);
  check(dl.CONSUMO.p === df.consumo_ponta_mw && dl.CONSUMO.h === df.consumo_ponta_hora && dl.CONSUMO.g === df.consumo_gwh, 'Balanço diário: consumption peak or energy differs between the table and the facts');
  check(dl.CONSUMO.a === df.consumo_acumulado_mes_gwh, 'Balanço diário: month-to-date consumption differs between the table and the facts');
  const fx = o.flex.find(f => f.d === day.d);
  check(fx && fx.t.length >= 92 && fx.t.length <= 100, `Balanço diário: ${fx?.t.length} quarter-hours in the flexibility chart`);
  if (fx) check(Math.abs(sum(fx.consumo) / 4 / 1000 / dl.CONSUMO.g - 1) < 0.02, `Balanço diário: quarter-hours sum to ${(sum(fx.consumo) / 4000).toFixed(1)} GWh, the table says ${dl.CONSUMO.g}`);
  if (fx) check(Math.max(...fx.bombagem) === Math.round(dl.CONSUMO_BOMBAGEM.p), 'Balanço diário: pumping peak in the chart differs from the table');
  const lastPeak = [...o.pontas].reverse().find(x => x.real != null);
  check(lastPeak?.d === day.d && lastPeak.real === dl.CONSUMO.p, `Balanço diário: peak chart ends on ${lastPeak?.d}=${lastPeak?.real}, the table says ${dl.CONSUMO.p}`);
  const fc = o.pontas.filter(x => x.prev != null);
  check(fc.length === 14 && fc[0].d > day.d, `Balanço diário: ${fc.length} forecast days, first ${fc[0]?.d}`);
  check(Math.max(...fc.map(x => x.prev)) === df.ponta_prevista_14d_mw, 'Balanço diário: highest forecast peak differs from the fact');
  check(fc.every(x => x.min <= x.prev && x.prev <= x.max), 'Balanço diário: a forecast lies outside its own interval');

  const mon = o.meses[o.meses.length - 1], ml = mon.l, mf = P['balanco-mensal'].factos;
  check(mon.m === o.meta.mes, `Balanço mensal: table ends on ${mon.m}, meta says ${o.meta.mes}`);
  check(ml.CONSUMO.g === mf.consumo_gwh && ml.PRODUCAO_RENOVAVEL.g === mf.producao_renovavel_gwh && ml.CONSUMO.p === mf.consumo_ponta_mw, 'Balanço mensal: table and facts differ');
  const h = o.historico[o.historico.length - 1];
  check(h.m === mon.m && h.consumo === ml.CONSUMO.g && h.eolica === ml.EOLICA.g, 'Balanço mensal: the history since 2011 and the month table differ');
  check(o.historico[0].m === '2011-01-01' && o.historico.length === (+mon.m.slice(0, 4) - 2011) * 12 + +mon.m.slice(5, 7), `Balanço mensal: history has ${o.historico.length} months from ${o.historico[0].m}`);

  const ev = o.evolucao[o.evolucao.length - 1], cf = P.consumo.factos;
  check(ev.m === o.meta.mes, `Evolução do consumo: series ends on ${ev.m}, an unfinished month`);
  check(ev.var_12m === cf.consumo_var_12_meses_pct && ev.var_12m_corrigida === cf.consumo_var_12_meses_corrigida_pct, 'Evolução do consumo: 12-month variation differs from the facts');
  const sLast = o.sensibilidade[o.sensibilidade.length - 1];
  check(sLast.gwh_por_grau_dia === cf.gwh_por_grau_dia_aquecimento_ano, 'Evolução do consumo: sensitivity differs from the facts');
  const yMax = Math.max(...o.perfil.map(x => x.ano));
  check(o.perfil.find(x => x.ano === yMax && x.hora === 21)?.consumo === cf.consumo_medio_21h_primavera_ano_mw, 'Evolução do consumo: spring profile at 21h differs from the facts');

  const cap = o.potencia[o.potencia.length - 1], rf = P.regimes.factos;
  check(cap.m === o.meta.mes && cap.total === rf.potencia_total_mw && cap.solar === rf.potencia_solar_instalada_mw && cap.eolica === rf.potencia_eolica_instalada_mw, 'Regimes: capacity chart and facts differ');
  const listed = ['carvao', 'gas', 'outra', 'hidrica', 'eolica', 'solar', 'biomassa'].reduce((s2, k) => s2 + (cap[k] ?? 0), 0);
  check(cap.total - listed >= 0 && cap.total - listed < 1000, `Regimes: total minus listed technologies is ${cap.total - listed} MW (batteries)`);
  const u = o.utilizacao[o.utilizacao.length - 1];
  check(u.eolica === rf.utilizacao_eolica_mes_pct && u.solar === rf.utilizacao_solar_mes_pct, 'Regimes: utilisation chart and facts differ');
  check(o.recordes.find(x => x.tipo === 'EOLICA')?.mw === rf.ponta_historica_eolica_mw && o.recordes.find(x => x.tipo === 'SOLAR')?.mw === rf.ponta_historica_solar_mw, 'Regimes: records table and facts differ');
}

// Mercado: the price, flow and system-services KPIs land on their charts.
{
  const m = area.mercado, P = m.paginas;
  const pf = P.precos.factos, inf = P.interligacoes.factos, sf = P['servicos-sistema'].factos;
  const last = m.precos[m.precos.length - 1];
  check(last.m === m.meta.mes, `Preços: monthly series ends on ${last.m}, an unfinished month`);
  check(last.pt === pf.preco_medio_mes_publicado_pela_ren_eur_mwh && last.ponderado === pf.preco_ponderado_pelo_consumo_mes_calculado_eur_mwh, 'Preços: the month price differs between the chart and the facts');
  check(last.pt === doc.mes.factos.preco_medio_eur_mwh, `Preços: ${last.pt} €/MWh, the Cockpit Mês says ${doc.mes.factos.preco_medio_eur_mwh}`);
  const ytd = m.precos.filter(p => +p.m.slice(0, 4) === m.meta.ano);
  check(Math.abs(sum(ytd.map(p => p.horas_nulo)) - pf.horas_preco_nulo_ou_negativo_ano) < 0.01 && Math.abs(sum(ytd.map(p => p.horas_200)) - pf.horas_preco_200_ou_mais_ano) < 0.01, 'Preços: the hours chart and the year-to-date facts differ');
  const prof = m.perfil_precos.filter(p => p.ano === m.meta.ano);
  const cheap = prof.reduce((a, b) => (b.pt < a.pt ? b : a));
  check(cheap.hora === pf.hora_do_dia_mais_barata_em_media && cheap.pt === pf.preco_medio_hora_mais_barata_eur_mwh, `Preços: cheapest hour ${cheap.hora}h ${cheap.pt} vs facts ${pf.hora_do_dia_mais_barata_em_media}h`);
  const flows = m.perfil_trocas.filter(p => p.ano === m.meta.ano);
  const imp = flows.reduce((a, b) => (b.importacao > a.importacao ? b : a));
  check(imp.hora === inf.hora_maior_importacao_media && Math.round(imp.importacao) === inf.importacao_media_maxima_mw, 'Interligações: peak import hour differs between the chart and the facts');
  check(m.linhas.length === inf.linhas_interligacao, `Interligações: ${m.linhas.length} lines in the table, facts say ${inf.linhas_interligacao}`);
  const low = m.precos.filter(p => p.m >= '2023-01-01').reduce((a, b) => (b.cap_importacao < a.cap_importacao ? b : a));
  check(low.cap_importacao === inf.capacidade_importacao_minima_mw, 'Interligações: lowest capacity month differs between the chart and the facts');
  const mfrr = m.regulacao.find(r => r.produto === 'mFRR' && r.ano === 2025);
  check(mfrr?.subir_gwh === sf.mfrr_2025_subir_gwh && mfrr?.descer_gwh === sf.mfrr_2025_descer_gwh, 'Serviços de sistema: mFRR chart and facts differ');
  const rd = m.reserva_mfrr[m.reserva_mfrr.length - 1];
  check(rd.d === m.meta.dia, `Serviços de sistema: reserve series ends on ${rd.d}`);
  const qmax = Math.max(...m.reserva_mfrr_dia.map(q => q.consumo + q.eolica + q.solar));
  check(Math.abs(qmax - rd.max) <= 2, `Serviços de sistema: the day chart peaks at ${qmax} MW, the daily series says ${rd.max}`);
  check(m.plataformas.filter(p => !p.ligada_em).map(p => p.plataforma).join() === sf.plataforma_por_ligar, 'Serviços de sistema: platform still to connect differs from the facts');
}

// Rede: the published figures behind each KPI agree with the tables they come from, and the map is there.
{
  const r = area.rede, P = r.paginas;
  const af = P.ativos.factos, qf = P.qualidade.factos, inf = P.incidentes.factos, cf = P.capacidade.factos;
  const inv = r.inventario[r.inventario.length - 1];
  check(inv.ano === 2025 && inv.km === af.km_total_2025 && inv.subestacoes === af.subestacoes_2025 && inv.mva === af.potencia_transformacao_mva_2025, 'Linhas e subestações: inventory and facts differ');
  check(r.subestacoes.filter(x => x.tipo === 'Subestação').length === inv.subestacoes, 'Linhas e subestações: substation list and inventory differ');
  check(Math.abs(sum(r.linhas.map(l => l.km)) - inv.km) <= 1, `Linhas e subestações: circuits add up to ${sum(r.linhas.map(l => l.km)).toFixed(1)} km, the inventory says ${inv.km}`);
  const tie = r.qualidade_causas.find(x => x.ano === 2025 && x.indicador === 'TIE_MIN');
  check(tie && Math.round((tie.proprias + tie.excecionais) * 100) === Math.round(qf.tie_2025_total_erse_min * 100) && tie.proprias === qf.tie_2025_causas_proprias_min, 'Qualidade: TIE split and facts differ');
  const av = r.disponibilidade[r.disponibilidade.length - 1];
  check(av.ano === 2025 && av.combinada === qf.disponibilidade_combinada_2025_pct, 'Qualidade: availability chart and facts differ');
  check(r.qualidade_factos.some(x => x.valor === qf.disponibilidade_referencia_pct && x.citacao) && r.qualidade_factos.some(x => x.valor === qf.sem_incumprimentos_padroes_individuais_desde && x.citacao), 'Qualidade: a quoted fact has no quote');
  const inc = r.incidentes[r.incidentes.length - 1];
  check(inc.total === inf.incidentes_com_impacto_na_rnt_2025 && inc.origem_mat === inf.incidentes_2025_com_origem_na_rede_de_muito_alta_tensao, 'Incidentes: chart and facts differ');
  check(r.apagao[0]?.t.endsWith(inf.apagao_hora_impacto) && r.apagao[r.apagao.length - 1]?.t.endsWith(inf.apagao_reposicao_completa_hora_segundo_a_erse), 'Incidentes: blackout chronology and facts differ');
  check(sum(r.capacidade_atribuivel.map(a => a.mva)) === cf.capacidade_ainda_atribuivel_mva && sum(r.capacidade_comprometida.map(x => x.mva + x.upp_upac_mva)) === cf.ja_atribuida_por_ligar_total_mva, 'Capacidade: tables and facts differ');
  const lots = proc => sum(r.leiloes.filter(l => l.procedimento === proc).map(l => l.mva));
  check(lots('Armazenamento autónomo') === cf.leilao_2026_armazenamento_lotes_mva && lots('Renovável com armazenamento') === cf.leilao_2026_renovavel_armazenamento_lotes_mva, 'Capacidade: auction lots and facts differ');
  check(r.leiloes_factos.filter(x => x.valor != null).every(x => x.citacao && x.citacao.includes(String(x.valor))), 'Capacidade: an auction figure is not in its own quote');
  const map = JSON.parse(readFileSync('public/data/rnt-mapa.json', 'utf8'));
  check(map.linhas.length === 3 && map.linhas.every(l => l.d.length > 1000) && map.subestacoes.length >= 100 && map.fonte.licenca === 'ODbL 1.0', 'Rede: the OpenStreetMap map is incomplete or uncredited');
}

// Sistema de gás: every KPI lands on its chart, the series stop where the portal does, and nothing repeats the Cockpit.
{
  const g = area.gas, P = g.paginas;
  const df = P['balanco-diario'].factos, mf = P['balanco-mensal'].factos, cf = P.consumo.factos, kf = P.mercado.factos;
  const day = g.dias[g.dias.length - 1];
  check(day.d === g.meta.dia_gas, `Gás · Balanço diário: series ends on ${day.d}, the gas day is ${g.meta.dia_gas}`);
  check(Math.abs(day.e_sines + day.e_espanha + day.e_carrico - df.entradas_na_rede_gwh) < 0.01 && Math.abs(day.s_grms + day.s_espanha + day.s_carrico - df.saidas_da_rede_gwh) < 0.01,
    'Gás · Balanço diário: entries or exits differ between the chart and the facts');
  const hrs = g.horas.find(h => h.d === day.d);
  check(hrs && hrs.t.length >= 23 && hrs.t.length <= 25, `Gás · Balanço diário: ${hrs?.t.length} hours on ${day.d}`);
  if (hrs) check(Math.max(...hrs.total) === df.hora_de_maior_consumo_mw, `Gás · Balanço diário: hourly chart peaks at ${Math.max(...hrs.total)} MW, the facts say ${df.hora_de_maior_consumo_mw}`);
  // The day is published in whole GWh and the hours are measured separately: up to 3% apart in late 2026.
  if (hrs) check(Math.abs(sum(hrs.total) / 1000 / day.consumo - 1) < 0.05, `Gás · Balanço diário: the hours add up to ${(sum(hrs.total) / 1000).toFixed(1)} GWh, the day is ${day.consumo} GWh`);
  check(day.acumulado_mes === df.consumo_acumulado_mes_gwh, 'Gás · Balanço diário: month-to-date differs between the series and the facts');
  check(df.consumo_gwh === undefined && df.gnl_existencias_pct === undefined, 'Gás · Balanço diário: a Cockpit figure (day consumption or LNG stock) is in the facts');

  const mon = g.meses[g.meses.length - 1];
  check(mon.m === g.meta.mes, `Gás · Balanço mensal: series ends on ${mon.m}, meta says ${g.meta.mes}`);
  check(g.meses[0].m === '2010-01-01' && g.meses.length === (+mon.m.slice(0, 4) - 2010) * 12 + +mon.m.slice(5, 7), `Gás · Balanço mensal: ${g.meses.length} months from ${g.meses[0].m}`);
  check(Math.abs(mon.e_sines + mon.e_espanha + mon.e_carrico - mf.entradas_na_rede_gwh) < 0.01 && mon.s_espanha === mf.saidas_espanha_gwh, 'Gás · Balanço mensal: chart and facts differ');
  const orig = g.origem.filter(o => o.m === mon.m);
  check(Math.abs(sum(orig.map(o => o.pct)) - 100) <= 0.2, `Gás · Balanço mensal: origins add up to ${sum(orig.map(o => o.pct))}%`);
  check(orig[0]?.origem === mf.origem_principal_do_aprovisionamento && orig[0]?.pct === mf.origem_principal_do_aprovisionamento_pct, 'Gás · Balanço mensal: main origin differs between the chart and the facts');
  const quadro = g.quadro_mensal.find(q => q.modelo === 2642 && q.rotulo === 'CONSUMO TOTAL');
  check(quadro?.v2 === mon.consumo, `Gás · Balanço mensal: REN's table says ${quadro?.v2} GWh, the series ${mon.consumo}`);

  const full = g.anual.filter(y => y.meses === 12);
  const top = full.reduce((a, b) => (b.consumo > a.consumo ? b : a));
  check(top.ano === cf.ano_de_maior_consumo_desde_2010 && top.consumo === cf.maior_consumo_anual_desde_2010_gwh, 'Gás · Consumo: the year of largest consumption differs between the chart and the facts');
  const v = g.variacoes[g.variacoes.length - 1];
  check(v.m === g.meta.mes && v.var_12m === cf.consumo_var_12_meses_pct, 'Gás · Consumo: 12-month variation differs from the facts');
  const sLast = g.sensibilidade[g.sensibilidade.length - 1];
  check(sLast.ano === g.meta.ano && sLast.gwh_por_grau_dia === cf.gwh_por_grau_dia_aquecimento_ano_calculado, 'Gás · Consumo: temperature sensitivity differs from the facts');
  const rec = g.recordes.find(r => r.tipo === 'CONSUMO_DIA');
  check(rec?.valor === cf.dia_de_maior_consumo_desde_2010_gwh, 'Gás · Consumo: record day differs from the facts');
  const fc = g.previsao.filter(x => x.prev != null);
  check(fc.length === 14 && fc[0].d > day.d, `Gás · Consumo: ${fc.length} forecast days, first ${fc[0]?.d}`);
  check(Math.max(...fc.map(x => x.prev)) === cf.previsao_convencional_maior_dia_14d_gwh, 'Gás · Consumo: highest forecast differs from the fact');
  check(fc.every(x => x.min <= x.prev && x.prev <= x.max), 'Gás · Consumo: a forecast lies outside its own interval');
  check(g.previsao.filter(x => x.backtest != null).length === 14, 'Gás · Consumo: the backtest does not cover 14 days');

  const mk = g.mercado_mensal[g.mercado_mensal.length - 1];
  check(mk.m === g.meta.mes && mk.pt === kf.preco_medio_gas_portugal_mes_eur_mwh, 'Gás · Mercado: month price differs between the chart and the facts');
  const ytd = g.mercado_mensal.filter(x => +x.m.slice(0, 4) === g.meta.ano);
  check(Math.round(sum(ytd.map(x => x.total_mwh))) === kf.gas_transacionado_portugal_acumulado_ano_mwh, 'Gás · Mercado: year-to-date volume differs between the chart and the facts');
  check(g.factos_publicados.filter(x => x.valor != null && x.unidade).every(x => x.citacao), 'Gás: a published figure has no quote');
  check(g.fontes.every(f => f.url?.startsWith('https://')), 'Gás: a source has no link');
}

// Terminal de GNL: REN's monthly table ends on the month the portal shows, the year to date adds up, the day series stops
// at the portal's day, and every published figure carries its words.
{
  const t = area.gnl, P = t.paginas;
  const nf = P.navios.factos, ef = P.existencias.factos, cf = P.cisternas.factos;
  const mon = t.meses[t.meses.length - 1];
  check(mon.m === t.meta.mes, `GNL: monthly series ends on ${mon.m}, meta says ${t.meta.mes}`);
  check(t.meses[0].m === '2010-01-01' && t.meses.length === (+mon.m.slice(0, 4) - 2010) * 12 + +mon.m.slice(5, 7), `GNL: ${t.meses.length} months from ${t.meses[0].m}`);
  const ytd = t.meses.filter(x => x.m.slice(0, 4) === mon.m.slice(0, 4));
  check(sum(ytd.map(x => x.navios)) === nf.navios_descarregados_no_ano_n, `GNL · Navios: the months add up to ${sum(ytd.map(x => x.navios))} ships, REN's year to date is ${nf.navios_descarregados_no_ano_n}`);
  check(Math.abs(sum(ytd.map(x => x.descarga)) - nf.energia_descarregada_no_ano_gwh) <= ytd.length, 'GNL · Navios: monthly energy and REN\'s year to date differ');
  check(Math.abs(sum(ytd.map(x => x.cisternas)) - cf.cisternas_no_ano_n) <= 0, 'GNL · Cisternas: monthly trucks and REN\'s year to date differ');
  const y25 = t.anual.find(y => y.ano === 2025);
  check(y25?.navios === nf.navios_2025_dados_tecnicos_n && y25?.cisternas === cf.cisternas_2025_dados_tecnicos_e_erse_n, 'GNL: 2025 ships or trucks differ from the publications');
  const day = t.dias[t.dias.length - 1];
  check(day.d === t.meta.dia_gas, `GNL · Existências: daily series ends on ${day.d}, the gas day is ${t.meta.dia_gas}`);
  const yr = t.dias.filter(x => x.d.slice(0, 4) === day.d.slice(0, 4) && x.emissao != null);
  check(Math.max(...yr.map(x => x.emissao)) === ef.maior_emissao_diaria_do_ano_gwh, 'GNL · Existências: the highest send-out differs between the chart and the facts');
  const stockYear = t.existencias_anos.find(y => y.ano === +day.d.slice(0, 4));
  check(stockYear && stockYear.gwh.length >= 334 && Math.max(...stockYear.gwh.filter(v => v != null)) === ef.existencias_maximas_do_ano_gwh, 'GNL · Existências: the year\'s stock curve and the facts differ');
  check(t.existencias_anos.filter(y => y.ano < +day.d.slice(0, 4)).every(y => y.gwh.length === (y.ano % 4 === 0 ? 366 : 365)), 'GNL · Existências: a past year has a gap in its stock curve');
  check(t.factos_publicados.filter(x => x.valor != null).every(x => x.citacao && x.url?.includes('#page=')), 'GNL: a published figure has no quote or page');
  check(cf.ano_com_mais_cisternas_desde_2010 === t.anual.filter(y => y.meses === 12).reduce((a, b) => (b.cisternas > a.cisternas ? b : a)).ano, 'GNL · Cisternas: the record year differs between the chart and the facts');
}

// Distribuição: the 29 concelhos add up to REN Portgás's published totals, ERSE's operators to the national total, and each
// KPI reads the fact the page and the reading share.
{
  const d = area.distribuicao, P = d.paginas;
  const cf = P.clientes.factos, rf = P.rede.factos, lf = P.contadores.factos, ef = P.emergencia.factos;
  const c25 = d.concelhos.filter(x => x.ano === 2025);
  check(c25.length === cf.concelhos_n && c25.length === 29, `Distribuição: ${c25.length} concelhos in 2025`);
  check(sum(c25.map(x => x.pontos)) === cf.pontos_de_abastecimento_2025_n, 'Distribuição · Clientes: the concelhos do not add up to the supply points');
  check(c25.every(x => x.pontos === x.web_pontos), 'Distribuição: a concelho has different supply points in the PDIRD and on portgas.pt');
  check(Math.round(sum(c25.map(x => x.mwh)) / 1000) === cf.energia_veiculada_2025_pdird_gwh, 'Distribuição · Clientes: the concelhos do not add up to the PDIRD energy');
  check(c25.find(x => x.pontos === Math.max(...c25.map(y => y.pontos)))?.concelho === cf.concelho_com_mais_pontos, 'Distribuição · Clientes: the largest concelho differs between the map and the facts');
  check([2022, 2023, 2024, 2025].every(y => d.concelhos.filter(x => x.ano === y).length === 29), 'Distribuição: a year lacks a concelho');
  const portgas = d.operadores.find(o => o.ord === 'REN Portgás');
  check(portgas?.pontos === cf.pontos_de_abastecimento_2025_n && portgas?.km === rf.extensao_da_rede_2025_km, 'Distribuição: ERSE and the Relatório Integrado differ for REN Portgás');
  check(d.operadores.length === 11 && sum(d.operadores.map(o => o.pontos)) === d.factos_publicados.find(f => f.id === 'DIST_ERSE_TOTAL_PONTOS')?.valor, 'Distribuição: the operators do not add up to ERSE\'s total');
  const rk = o => d.ranking.filter(r => r.indicador === o);
  check(rk('LEITURAS_64_DIAS').find(r => r.ord === 'REN Portgás')?.pct === lf.frequencia_de_leitura_2025_pct, 'Distribuição · Contadores: the ranking and the facts differ');
  check(rk('EMERGENCIAS_60_MIN').find(r => r.ord === 'REN Portgás')?.pct === ef.chegada_ate_60_minutos_2025_pct, 'Distribuição · Emergência: the ranking and the facts differ');
  const rd = (k, q) => d.leituras.find(x => x.indicador === k && x.ano === 2025 && x.trimestre === q)?.n;
  check(['LEITURAS_ORD', 'LEITURAS_CLIENTES', 'LEITURAS_64_DIAS'].every(k => [1, 2, 3, 4].reduce((s, q) => s + rd(k, q), 0) === rd(k, null)), 'Distribuição · Contadores: the quarters do not add up to the year');
  const kp = (k, y) => d.indicadores.find(x => x.chave === k && x.ano === y)?.valor;
  check(kp('EMERGENCIAS', 2025) === ef.emergencias_2025_n && kp('TEMPO_EMERGENCIAS', 2025) === ef.tempo_medio_de_resposta_as_emergencias_2025_min, 'Distribuição · Emergência: the yearly table and the facts differ');
  check(d.factos_publicados.filter(x => x.valor != null).every(x => x.citacao && x.url?.includes('#page=')), 'Distribuição: a published figure has no quote or page');
}

// Gases renováveis: the daily heating value ends on the portal's day, ERSE's points all lie inside the Wobbe limits the
// page draws, and the projected injection per concelho matches the facts.
{
  const g = area['gases-renovaveis'], P = g.paginas;
  const qf = P.qualidade.factos, bf = P.biometano.factos, hf = P.hidrogenio.factos;
  const last = g.pcs_dias[g.pcs_dias.length - 1];
  check(last?.d === g.meta.dia_gas, `Gases renováveis · Qualidade: the daily heating value ends on ${last?.d}, the gas day is ${g.meta.dia_gas}`);
  check(g.qualidade.length === qf.pontos_monitorizados_n && g.qualidade.length === 10, `Gases renováveis · Qualidade: ${g.qualidade.length} monitored points`);
  const w = g.limites.find(l => l.caracteristica === 'Índice de Wobbe');
  check(w && g.qualidade.every(p => p.wobbe_min >= w.minimo && p.wobbe_max <= w.maximo), 'Gases renováveis · Qualidade: a point is outside the Wobbe limits');
  check(Math.min(...g.qualidade.map(p => p.wobbe_min)) === qf.wobbe_minimo_registado_2025_mj_m3, 'Gases renováveis · Qualidade: the Wobbe minimum differs between the chart and the facts');
  check(g.renovavel_concelhos.length === bf.concelhos_com_injecao_projetada_n && g.renovavel_concelhos[0]?.concelho === bf.concelho_com_maior_injecao_projetada, 'Gases renováveis · Biometano: the projection chart and the facts differ');
  check(hf.limite_na_rede_de_transporte_pct === 10 && hf.limite_nas_redes_de_distribuicao_pct === 20, 'Gases renováveis · Hidrogénio: the limits are not those of the 2025 regulations');
  check(g.marcos.length >= 5 && g.marcos.every(m => m.url?.includes('#page=')), 'Gases renováveis: a milestone has no page');
  check(g.factos_publicados.filter(x => x.valor != null).every(x => x.citacao && x.url?.includes('#page=')), 'Gases renováveis: a published figure has no quote or page');
}

// Armazenamento: the stock above 100% is explained by the commercial capacity, the 1 November values come from the day
// series, and the cavities add up to the published total.
{
  const a = area.armazenamento, P = a.paginas;
  const xf = P.existencias.factos, mf = P['injecao-extracao'].factos, vf = P.cavidades.factos;
  const mon = a.meses[a.meses.length - 1];
  check(mon.m === a.meta.mes && mon.existencias === xf.existencias_no_fim_do_mes_gwh, 'Armazenamento · Existências: the month\'s stock differs between the table and the facts');
  const day = a.dias[a.dias.length - 1];
  check(day.d === a.meta.dia_gas, `Armazenamento: daily series ends on ${day.d}, the gas day is ${a.meta.dia_gas}`);
  const nov = a.novembro.find(n => n.ano === +day.d.slice(0, 4));
  check(!nov || nov.pct === xf.enchimento_a_1_de_novembro_do_ano_pct, 'Armazenamento · Existências: the 1 November fill differs between the chart and the facts');
  const ref = a.referencia.filter(r => r.ano >= 2015);
  check(ref.every(r => Math.abs(r.gwh - xf.capacidade_comercial_gwh) <= 10), `Armazenamento: the Data Hub percentage no longer divides by ${xf.capacidade_comercial_gwh} GWh (${ref.map(r => r.gwh).join(', ')})`);
  const ytd = a.meses.filter(x => x.m.slice(0, 4) === mon.m.slice(0, 4));
  check(sum(ytd.map(x => x.injecao)) === mf.injecao_no_ano_gwh && sum(ytd.map(x => x.extracao)) === mf.extracao_no_ano_gwh, 'Armazenamento · Injeção e extração: monthly sums and REN\'s year to date differ');
  check(sum(a.cavidades.map(x => x.gwh)) === vf.capacidade_das_cavidades_pdirg_gwh && a.cavidades.length === vf.cavidades_em_operacao_n, 'Armazenamento · Cavidades: the cavities do not add up to the published total');
  check(a.enchimento.filter(y => y.ano < +day.d.slice(0, 4)).every(y => y.gwh.length === (y.ano % 4 === 0 ? 366 : 365)), 'Armazenamento: a past year has a gap in its fill curve');
  check(a.factos_publicados.filter(x => x.valor != null).every(x => x.citacao && x.url?.includes('#page=')), 'Armazenamento: a published figure has no quote or page');
}

// Investimento: the segments the chart stacks are the ones the facts total, the plans are proposals, and the licensing
// counts come from the cases on the page. Figures from web pages carry the page's link instead of a PDF page.
{
  const v = area.investimento, P = v.paginas;
  const rf = P.realizado.factos, tf = P.pdirt.factos, gf = P.pdirg.factos, lf = P.licenciamento.factos;
  const tot = per => Math.round(10 * sum(v.capex.filter(c => c.periodo === per).map(c => c.capex))) / 10;
  check(Math.abs(tot('2025') - rf.investimento_2025_milhoes_eur) <= 0.2 && Math.abs(tot('9M2026') - rf.investimento_de_janeiro_a_setembro_de_2026_milhoes_eur) <= 0.2,
    'Investimento · Realizado: the segments do not add up to the totals in the facts');
  check(v.capex.find(c => c.periodo === '2025' && c.segmento === 'ELETRICIDADE')?.capex === rf.investimento_na_eletricidade_2025_milhoes_eur, 'Investimento · Realizado: electricity differs between the chart and the facts');
  check(/por aprovar/.test(tf.estado_texto) && /por aprovar/.test(gf.estado_texto), 'Investimento: a network plan is not shown as a proposal');
  check(v.pdirt_complementares.length === tf.projetos_complementares_n, 'Investimento · PDIRT: the complementary projects differ between the chart and the facts');
  check(v.aia.length === lf.processos_com_proponente_ren_n && v.aia.filter(a => !a.decisao).length === lf.processos_sem_decisao_registada_n, 'Investimento · Licenciamento: the cases differ between the table and the facts');
  check(v.aia.every(a => a.url?.startsWith('https://siaia.apambiente.pt/ProcessoAIA/Detalhes/')), 'Investimento · Licenciamento: a case has no link to SIAIA');
  const web = ['https://www.ren.pt/media/noticias/', 'https://www.ren.pt/pt-pt/media/noticias/', 'https://www.dgeg.gov.pt/'];
  check(v.factos_publicados.filter(x => x.valor != null || x.citacao).every(x => x.citacao && (x.url?.includes('#page=') || web.some(w => x.url?.startsWith(w)))),
    'Investimento: a published figure has no quote, or no page and no web page');
  check(v.marcos.length >= 8 && v.marcos.every(m => m.url), 'Investimento: a milestone has no source');
}

// Gestão de ativos: the tables the charts draw are the ones the facts count, and every published figure keeps its page.
{
  const v = area.ativos, P = v.paginas;
  const idf = P.idade.factos, faf = P.falhas.factos;
  check(v.transformadores.length === idf.transformadores_de_potencia_n && v.transformadores.length === faf.transformadores_de_potencia_n,
    'Ativos · Idade: the transformers differ between the table, the facts and ERSE');
  check(v.transformadores.every(t => t.fabrico && t.servico && t.url?.includes('#page=')), 'Ativos · Idade: a transformer has no year or no page');
  check(v.subestacoes.length === idf.subestacoes_n, 'Ativos · Idade: the substations differ between the chart and the facts');
  check(v.programas.length === idf.programas_de_fim_de_vida_util_propostos_no_pdirg_n && sum(v.programas.map(p => p.keur_ano)) === idf.investimento_anual_dos_programas_mil_eur_calculado,
    'Ativos · Idade: the end-of-life programmes differ between the table and the facts');
  check(v.fiabilidade.length === 8 && v.trimestres.length === 4, 'Ativos · Falhas: Quadro B or Quadro 3-6 is incomplete');
  check(v.especies.every(e => e.citacao.includes(String(e.pct).replace('.', ','))), 'Ativos · Vegetação: a species share is not in its quote');
  check(v.factos_publicados.filter(x => x.valor != null || x.citacao).every(x => x.citacao && x.url?.includes('#page=')),
    'Ativos: a published figure has no quote or no page');
  check(v.discrepancias.length === 3, 'Ativos: a discrepancy is missing');
}

// Território: our open-data calculations stay inside their totals, every year since 2009 is there, and REN's figures keep
// their page or their web page.
{
  const v = area.territorio, P = v.paginas;
  const km = (rede, classe) => v.km_classificadas.find(k => k.rede === rede && k.classe === classe)?.km;
  for (const rede of ['linha', 'gasoduto']) {
    const any = km(rede, 'Qualquer'), total = km(rede, 'Total'), parts = ['ZEC', 'ZPE', 'Área protegida'].map(c => km(rede, c));
    check(any != null && total != null && any <= total && parts.every(p => p <= any) && any <= sum(parts), `Território · Áreas protegidas: the ${rede} km do not fit inside each other`);
  }
  check(v.ardidas.length === 17 && v.ardidas[0].ano === 2009 && v.ardidas.at(-1).ano === 2025, 'Território · Incêndios: a year of burnt areas is missing');
  check(v.kristin.length === P.clima.factos.subestacoes_com_dados_n, 'Território · Clima: the substations differ between the map and the facts');
  check(v.cegonhas.length === 3, 'Território · Áreas protegidas: the stork table is incomplete');
  const web = ['https://www.ren.pt/media/noticias/', 'https://www.ren.pt/pt-pt/media/noticias/', 'https://www.pgdlisboa.pt/'];
  check(v.factos_publicados.filter(x => x.valor != null || x.citacao).every(x => x.citacao && (x.url?.includes('#page=') || web.some(w => x.url?.startsWith(w)))),
    'Território: a published figure has no quote, or no page and no web page');
  check(v.discrepancias.length === 3, 'Território: a discrepancy is missing');
}

// Finanças and Internacional: the charts add up to the published totals the KPIs show, and every figure keeps its page or
// its web page (the 9M2026 press release).
{
  const f = area.financas, i = area.internacional;
  const pub = (d, id) => d.factos_publicados.find(x => x.id === id)?.valor;
  const web = ['https://www.ren.pt/media/noticias/'];
  for (const [name, d] of [['Finanças', f], ['Internacional', i]]) {
    check(d.factos_publicados.filter(x => x.valor != null || x.citacao).every(x => x.citacao && (x.url?.includes('#page=') || web.some(w => x.url?.startsWith(w)))),
      `${name}: a published figure has no quote, or no page and no web page`);
  }
  check(f.anos.length === 3 && f.anos.at(-1).ebitda === pub(f, 'FIN_EBITDA_2025') && f.anos.at(-1).resultado_liquido === pub(f, 'FIN_RL_2025'),
    'Finanças · Resultados: the yearly table does not end on the published 2025 figures');
  const pr = f.ponte_resultado;
  check(Math.abs(pr.filter(p => p.tipo === 'variacao').reduce((s, p) => s + p.meur, pr[0].meur) - pr.at(-1).meur) < 0.15, 'Finanças · Resultados: the bridge does not reach the 2025 net profit');
  check(Math.abs(sum(f.negocios.map(n => n.rab_9m26)) - f.nove_meses.at(-1).rab_medio) < 0.15, 'Finanças · Base de ativos: the businesses do not add up to the group RAB');
  check(Math.abs(sum(f.domestico.filter(d => d.nivel === 1).map(d => d.v2025)) - pub(f, 'FIN_EBITDA_DOM')) < 0.15, 'Finanças · Base de ativos: the domestic table does not add up to its EBITDA');
  const pd = f.ponte_divida;
  check(Math.abs(pd.filter(p => p.tipo === 'variacao').reduce((s, p) => s + p.meur, pd[0].meur) - pd.at(-1).meur) < 0.25, 'Finanças · Dívida: the bridge does not reach the September net debt');
  check(Math.abs(sum(f.maturidades.map(m => m.divida)) - pub(f, 'FIN_DIVIDA_BRUTA')) <= 1, 'Finanças · Dívida: the maturities do not add up to the gross debt');
  check(f.custo_divida.length === 11 && f.notacoes.length === 3, 'Finanças · Dívida: a year of the cost of debt or a rating is missing');
  for (const e of ['Electrogas', 'HCB']) check(Math.abs(sum(i.acionistas.filter(a => a.empresa === e).map(a => a.pct)) - 100) < 0.01, `Internacional: the ${e} shareholders do not add up to 100%`);
  check(i.aquisicoes.length === 4 && i.concessoes.length === 10 && i.ebitda.length === 6, 'Internacional: an acquisition, a concession or an EBITDA line is missing');
  check(Math.abs(sum(i.ebitda.map(e => e.v2025)) - pub(i, 'INT_EBITDA_2025')) < 0.15, 'Internacional · Transemel: the EBITDA lines do not add up to the published total');
  check(i.discrepancias.length === 1, 'Internacional: a discrepancy is missing');
}

// Sustentabilidade and Pessoas e segurança: the tables add up to the published totals, and every figure keeps its page or its
// web page. Where the report disagrees with itself (the methane target, the training hours by area, the frequency index),
// the pages show both values, so those are counted as discrepancies, not checked.
{
  const s = area.sustentabilidade, p = area.pessoas;
  const pub = (d, id) => d.factos_publicados.find(x => x.id === id)?.valor;
  const web = ['https://www.ren.pt/media/noticias/'];
  for (const [name, d] of [['Sustentabilidade', s], ['Pessoas', p]]) {
    check(d.factos_publicados.filter(x => x.valor != null || x.citacao).every(x => x.citacao && (x.url?.includes('#page=') || web.some(w => x.url?.startsWith(w)))),
      `${name}: a published figure has no quote, or no page and no web page`);
  }
  check(s.emissoes.length === 3 && s.emissoes.every(e => Math.abs(e.ambito1 + e.ambito2 - e.ambitos12) <= 1 && Math.abs(e.ambitos12 + e.ambito3 - e.total) <= 1),
    'Sustentabilidade · Emissões: the scopes do not add up to the totals');
  check(s.emissoes.at(-1).ambitos12 === pub(s, 'SUS_A12_2025'), 'Sustentabilidade · Emissões: the table does not end on the published 2025 figure');
  for (const ano of [2023, 2024, 2025]) {
    const total = { 2023: 'SUS_CH4_2023', 2024: 'SUS_CH4_2024', 2025: 'SUS_CH4_2025' }[ano];
    check(Math.abs(sum(s.metano.filter(m => m.ano === ano).map(m => m.tco2)) - pub(s, total)) <= 1, `Sustentabilidade · Metano: the companies do not add up to ${ano}`);
  }
  check(s.metas.length === 4 && s.compromissos.length === 15 && s.notacoes.length === 6 && s.taxonomia.length === 12,
    'Sustentabilidade: a target, a commitment, a rating or a Taxonomy figure is missing');
  check(s.energia.length === 5 && s.agua.length === 4 && s.sf6.length === 3, 'Sustentabilidade · Energia e água: a year is missing');
  check(s.discrepancias.length === 3, 'Sustentabilidade: a discrepancy is missing');
  const serie = (ind, ano) => p.series.find(x => x.indicador === ind && x.ano === ano)?.valor;
  for (const ano of [2023, 2024, 2025]) check(serie('Homens', ano) + serie('Mulheres', ano) === serie('Colaboradores', ano), `Pessoas: men and women do not add up to ${ano}`);
  check(serie('Colaboradores', 2025) === pub(p, 'PES_TOTAL_2025'), 'Pessoas · Colaboradores: the series does not end on the published 2025 figure');
  check(p.formacao_areas.length === 12 && p.seguranca.length === 9 && p.acidentes.length === 2, 'Pessoas: a training area, a safety index or an accident row is missing');
  check(p.acidentes.every(a => a.mortais === 0), 'Pessoas · Segurança: the 2025 table has fatal accidents the page does not show');
  check(p.discrepancias.length === 3, 'Pessoas: a discrepancy is missing');
}

// Telecomunicações, Compras, Regulação and Garantias de Origem: every figure keeps its page or its web page (the EEGO's
// statistics workbook has no pages: its quotes give the sheet and the cells), and the tables match the published figures.
{
  const t = area.telecom, c = area.compras, r = area.regulacao, g = area['garantias-origem'];
  const pub = (d, id) => d.factos_publicados.find(x => x.id === id)?.valor;
  const web = ['https://www.ren.pt/media/noticias/', 'https://eego.ren.pt/EEGO/Statistics'];
  for (const [name, d] of [['Telecomunicações', t], ['Compras', c], ['Regulação', r], ['Garantias de Origem', g]]) {
    check(d.factos_publicados.filter(x => x.valor != null || x.citacao).every(x => x.citacao && (x.url?.includes('#page=') || web.some(w => x.url?.startsWith(w)))),
      `${name}: a published figure has no quote, or no page and no web page`);
  }
  check(sum(t.receitas.map(x => x.pct)) === 100 && t.variacoes.length === 4, 'Telecomunicações: the markets do not add up to 100% or a service is missing');
  check(c.anos.length === 3 && c.anos.at(-1).volume === pub(c, 'COM_VOLUME_2025') && sum(c.niveis.map(x => x.pct)) === 100,
    'Compras: a year is missing, the table does not end on the published 2025 volume, or the levels do not add up to 100%');
  check(c.contratos.length >= 175 && c.contratos.every(x => x.url?.startsWith('https://www.base.gov.pt/') && x.preco_eur > 0 && x.prazo_dias > 0 && x.fim_calculado),
    'Compras · Contratos: a contract is missing, or has no BASE link, price, execution period or end');
  check(r.proveitos.length === 7 && r.tarifas.length === 14, 'Regulação: an activity or a tariff is missing');
  check(r.obrigacoes.length === 20 && r.obrigacoes.every(o => o.citacao && o.prazo_texto && o.url?.includes('#page=') && o.proximo_prazo >= c.hoje
    && (o.evid_tipo == null || (o.evid_texto && o.evid_url?.includes('#page=')))), 'Regulação · Reporte: an obligation has no quote, deadline, page or next deadline, or its evidence has no page');
  check(Math.abs(sum(r.proveitos.filter(x => x.setor === 'Eletricidade').map(x => x.atual)) - pub(r, 'REG_EE_REN_PP_2026')) <= 1,
    'Regulação: the electricity activities do not add up to the published 2026 total');
  const goYears = [...new Set(g.fluxos.map(x => x.ano))].sort();
  check(goYears.length >= 3 && goYears.at(-1) === g.edicao?.ano, 'Garantias de Origem: the flows do not end on the edition of the EEGO statistics');
  for (const ano of goYears) {
    const tot = g.fluxos.find(x => x.fluxo === 'Emissão' && x.ano === ano)?.go;
    check(sum(g.tecnologias.filter(x => x.ano === ano).map(x => x.go)) === tot && tot === pub(g, `GO_EEGO_${ano}_EMISSAO_TRANSACAO`),
      `Garantias de Origem: the technologies do not add up to the ${ano} issuance`);
  }
  check(g.fluxos.length === 10 * goYears.length && g.discrepancias.length === 2, 'Garantias de Origem: a flow or a discrepancy is missing');
}

// ---------- Recorded agent answers ----------
const ENGLISH = /\b(the|using|queries|values|table|separate|monthly|published|let me|I will|based on)\b/i;
const answers = Object.values(cowork.routes).flat();
check(answers.length >= 15, `only ${answers.length} recorded answers`);
for (const r of ['inicio', 'cockpit/hoje', 'cockpit/mes', 'cockpit/ano', 'alertas/abertos', 'alertas/historico']) check(cowork.routes[r]?.length >= 2, `no question set for ${r}`);
for (const q of answers) {
  check(q.status === 'completed', `${q.id}: agent status ${q.status}`);
  check(q.text.length > 40, `${q.id}: empty answer`);
  check(q.sql.length >= 1, `${q.id}: no SQL recorded`);
  check(!ENGLISH.test(q.text), `${q.id}: English in the answer: ${q.text.match(ENGLISH)?.[0]}`);
  lint(q.id, q.text);
}

if (fails.length) {
  console.error(`check-data: ${fails.length} problem(s)\n - ${fails.join('\n - ')}`);
  process.exit(1);
}
const areaChecks = Object.values(area).reduce((n, d) => n + (d.verificacao?.length ?? 0), 0);
console.log(`check-data: all checks passed (${doc.mes.verificacao.length + areaChecks} published figures, ${doc.alertas.length} alerts, ${readings} page readings, ${answers.length} agent answers)`);
