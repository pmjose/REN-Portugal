import { MessageSquareText, Sparkles } from 'lucide-react';
import { useDoc } from '../../data/store';
import { factNum, factStr, mes, num, pct, signed } from '../../data/fmt';
import { CapacityChart, RenewableShareChart, YearConsumptionChart } from '../../charts/ano';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { BriefCard, ChartCard, Freshness, Kpi, Provenance, ViewLoading } from '../kit';
import { useCowork } from '../../state';
import type { Projection } from '../../data/types';

/** 2026 so far, December as published, the rest of December as forecast, against 2025: one horizontal bar each. */
function ProjectionBars({ p, year, record }: { p: Projection; year: number; record: { year: number; gwh: number } | null }) {
  const max = Math.max(p.total_max_gwh, p.ano_anterior_gwh) * 1.02;
  const w = (x: number) => `${(100 * x) / max}%`;
  return (
    <div className="v-proj">
      <div className="v-proj-row">
        <span className="v-proj-label">{year - 1}</span>
        <div className="v-proj-track"><i className="is-prev" style={{ width: w(p.ano_anterior_gwh) }} /></div>
        <b>{num(p.ano_anterior_gwh)} GWh</b>
      </div>
      <div className="v-proj-row">
        <span className="v-proj-label">{year}</span>
        <div className="v-proj-track">
          <i className="is-pub" style={{ width: w(p.publicado_gwh) }} title={`Janeiro a novembro: ${num(p.publicado_gwh)} GWh`} />
          <i className="is-dec" style={{ width: w(p.dezembro_real_gwh) }} title={`Dezembro publicado (${p.dezembro_real_dias} dias): ${num(p.dezembro_real_gwh)} GWh`} />
          <i className="is-fc" style={{ width: w(p.dezembro_previsto_gwh) }} title={`Dezembro previsto (${p.dezembro_previsto_dias} dias): ${num(p.dezembro_previsto_gwh, 1)} GWh`} />
          <span className="v-proj-range" style={{ left: w(p.total_min_gwh), width: `calc(${w(p.total_max_gwh)} - ${w(p.total_min_gwh)})` }} />
          {record && <span className="v-proj-record" style={{ left: w(record.gwh) }} />}
        </div>
        <b>{num(p.total_gwh)} GWh</b>
      </div>
      <ul className="v-proj-key">
        <li><i className="is-pub" />Janeiro a novembro, publicado ({num(p.publicado_gwh)} GWh)</li>
        <li><i className="is-dec" />Dezembro publicado, {p.dezembro_real_dias} dias ({num(p.dezembro_real_gwh)} GWh)</li>
        <li><i className="is-fc" />Dezembro previsto, {p.dezembro_previsto_dias} dias ({num(p.dezembro_previsto_gwh, 1)} GWh)</li>
        <li><i className="is-range" />Intervalo de 80% ({num(p.total_min_gwh)} a {num(p.total_max_gwh)} GWh)</li>
        {record && <li><i className="is-record" />Máximo anterior: {record.year}</li>}
      </ul>
    </div>
  );
}

export default function Ano() {
  const s = useDoc();
  const { show } = useCowork();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const doc = s.data;
  const a = doc.ano;
  const f = a.factos;
  const n = (k: string) => factNum(f, k);
  const year = doc.meta.ano;
  const upTo = factStr(f, 'ate_mes_texto');
  const scope = `Janeiro a ${upTo} de ${year}`;
  const recYear = n('maximo_anterior_ano');
  const recGwh = n('maximo_anterior_gwh');
  const record = recYear != null && recGwh != null ? { year: recYear, gwh: recGwh } : null;
  const beatsRecord = f.projecao_supera_maximo === true;

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <Freshness doc={doc} scope="ano" />
        <button type="button" className="v-cowork-btn" onClick={show}><MessageSquareText size={16} aria-hidden />Perguntar ao CoWork</button>
      </div>

      <BriefCard label={`Briefing de ${year}, até ${upTo}`} briefing={a.briefing} facts={f} />

      <div className="v-kpis">
        <Kpi label="Consumo de eletricidade" scope={scope} value={num(n('consumo_gwh'))} unit="GWh"
          delta={{ text: `${signed(n('consumo_var_pct'))}% face ao mesmo período de ${year - 1}`, tone: 'neutral' }}
          note={`Corrigido de temperatura e dias úteis: ${signed(n('consumo_var_corrigida_pct'))}%`} />
        <Kpi label="Projeção para o ano" scope={`${year}, Snowflake ML`} value={num(n('projecao_gwh'))} unit="GWh"
          delta={{ text: `${signed(n('projecao_var_pct'))}% face a ${year - 1}${beatsRecord ? ': novo máximo' : ''}`, tone: beatsRecord ? 'good' : 'neutral' }}
          note={`Intervalo de 80%: ${num(n('projecao_min_gwh'))} a ${num(n('projecao_max_gwh'))} GWh · a REN estima cerca de +2,5%`} />
        <Kpi label="Renováveis no abastecimento" scope={scope} value={pct(n('renovavel_pct_abastecimento'))}
          delta={{ text: `Máximo mensal: ${pct(n('maior_renovavel_mensal_pct_abastecimento'))} em ${factStr(f, 'meses_maior_renovavel')}`, tone: 'neutral' }}
          note={`Eólica ${pct(n('eolica_pct_abastecimento'))} · hídrica ${pct(n('hidrica_pct_abastecimento'))} · solar ${pct(n('solar_pct_abastecimento'))} · biomassa ${pct(n('biomassa_pct_abastecimento'))}`} />
        <Kpi label="Potência solar instalada" scope={`Fim de ${upTo} de ${year}`} value={num(n('potencia_solar_mw'))} unit="MW"
          delta={{ text: `${signed(n('potencia_solar_aumento_mw'), 0)} MW em 12 meses`, tone: 'good' }}
          note={`Eólica ${num(n('potencia_eolica_mw'))} MW (${signed(n('potencia_eolica_aumento_mw'), 0)}) · sistema ${num(n('potencia_total_mw'))} MW`} />
        <Kpi label="Saldo importador" scope={scope} value={pct(n('saldo_importador_pct_abastecimento'))}
          delta={{ text: `Gás natural: ${pct(n('producao_gas_natural_pct_abastecimento'))} do abastecimento`, tone: 'neutral' }}
          note="Percentagens do abastecimento, pelo método da REN" />
        <Kpi label="Consumo de gás" scope={scope} value={`${signed(n('consumo_gas_var_pct'))}%`}
          delta={{ text: `Segmento convencional ${signed(n('consumo_gas_convencional_var_pct'))}%`, tone: 'neutral' }}
          note={`Produção de eletricidade ${signed(n('consumo_gas_para_eletricidade_var_pct'))}%, face ao mesmo período de ${year - 1}`} />
      </div>

      <div className="v-grid">
        <ChartCard wide title={`${year}: o ano de maior consumo de sempre?`} ask="projecao"
          sub={`Consumo publicado mais a previsão Snowflake ML até 31 de dezembro, face a ${year - 1}`}
          foot={<span className="v-foot-ai"><Sparkles size={13} aria-hidden />A REN escreveu a 2 de dezembro que {year} «poderá ser o ano de maior consumo de sempre», cerca de 2,5% acima de {year - 1}. O modelo chega a {signed(a.projecao.var_pct)}%.</span>}>
          <ProjectionBars p={a.projecao} year={year} record={record} />
        </ChartCard>

        <ChartCard wide title={`Consumo mensal: ${year} face a ${year - 1}`} sub="GWh por mês, publicados pela REN"
          legend={<Legend items={[{ label: String(year), color: C.atual }, { label: String(year - 1), color: C.anterior }]} />}>
          <YearConsumptionChart data={a.meses} />
        </ChartCard>

        <ChartCard title="Renováveis no abastecimento, mês a mês" sub={`${mes(a.meses[0].m)} a ${mes(a.meses[a.meses.length - 1].m)} · % do abastecimento, por fonte`} ask="renovavel-ano"
          legend={<Legend items={[{ label: 'Hídrica', color: C.hidrica }, { label: 'Eólica', color: C.eolica }, { label: 'Solar', color: C.solar }, { label: 'Biomassa', color: C.biomassa }, { label: 'Total renovável', ink: true }]} />}>
          <RenewableShareChart data={a.meses} />
        </ChartCard>

        <ChartCard title="Potência instalada, últimos 24 meses" sub="MW no fim de cada mês" ask="potencia"
          legend={<Legend items={[{ label: 'Hídrica', color: C.hidrica }, { label: 'Gás natural', color: C.gas }, { label: 'Eólica', color: C.eolica }, { label: 'Solar', color: C.solar }]} />}>
          <CapacityChart data={a.potencia} />
        </ChartCard>
      </div>
      <Provenance doc={doc} />
    </div>
  );
}
