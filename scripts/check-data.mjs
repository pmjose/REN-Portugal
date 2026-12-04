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
check(lastGas.d === hf.dia && lastGas.gnl_pct === hf.gnl_existencias_pct && lastGas.consumo === hf.gas_consumo_gwh && lastGas.cobertura === hf.gnl_dias_cobertura,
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
const ungrounded = (txt, facts) => {
  const vals = factValues(facts);
  return (txt.match(/\d{1,3}(?: \d{3})+(?:,\d+)?|\d+(?:,\d+)?/g) ?? []).filter(t => !vals.has(Math.round(+t.replace(/ /g, '').replace(',', '.') * 100) / 100));
};
const lint = (where, txt) => {
  const br = words(txt, BR), old = words(txt, PRE_AO90), v = vendors(txt);
  check(!br.length, `${where}: Brazilian-Portuguese word(s) ${br.join(', ')}`);
  check(!old.length, `${where}: pre-1990 spelling ${old.join(', ')}`);
  check(!v.length, `${where}: vendor name(s) ${v.join(', ')}`);
  check(!/\bEUR\b/.test(txt), `${where}: writes EUR instead of €`);
};

for (const scope of ['hoje', 'mes', 'ano']) {
  const b = doc[scope].briefing.texto;
  check(b && b.titulo && Array.isArray(b.pontos) && b.pontos.length === 3 && b.a_acompanhar, `${scope}: brief is incomplete`);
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
console.log(`check-data: all checks passed (${doc.mes.verificacao.length} REN figures, ${doc.alertas.length} alerts, ${answers.length} agent answers)`);
