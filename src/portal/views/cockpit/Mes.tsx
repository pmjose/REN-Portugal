import { CircleCheck, CircleX, MessageSquareText } from 'lucide-react';
import { useDoc } from '../../data/store';
import { factNum, factStr, mes, num, pct, signed } from '../../data/fmt';
import { MonthGasChart, MonthMixChart, MonthPriceChart, SourcesCompareChart } from '../../charts/mes';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { BriefCard, ChartCard, Freshness, Kpi, Provenance, ViewLoading } from '../kit';
import { useCowork } from '../../state';

// REN check names as the SQL writes them («Nov consumo var. corrigida % x10») into reader-facing labels and values.
function checkLabel(name: string, mesNome: string) {
  return name
    .replace(/^Jan-Nov /, `Janeiro a ${mesNome} · `)
    .replace(/^Nov /, `${mesNome[0].toUpperCase()}${mesNome.slice(1)} · `)
    .replace(' var. homóloga', ', variação homóloga').replace(' var. corrigida', ', variação corrigida').replace(' var.', ', variação')
    .replace(/ %( x10)?$/, '');
}
const checkValue = (name: string, v: number) => (name.endsWith('x10') ? `${signed(v / 10)}%` : name.includes('var') ? `${signed(v, 0)}%` : `${num(v)}%`);

export default function Mes() {
  const s = useDoc();
  const { show } = useCowork();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const doc = s.data;
  const m = doc.mes;
  const f = m.factos;
  const n = (k: string) => factNum(f, k);
  const month = mes(doc.meta.mes);
  const monthName = month.split(' ')[0];
  const lastYear = mes(`${Number(doc.meta.mes.slice(0, 4)) - 1}${doc.meta.mes.slice(4)}`);
  const allOk = m.verificacao.every(c => c.ok);

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <Freshness doc={doc} scope="mes" />
        <button type="button" className="v-cowork-btn" onClick={show}><MessageSquareText size={16} aria-hidden />Perguntar ao CoWork</button>
      </div>

      <BriefCard label={`Briefing de ${month}`} briefing={m.briefing} facts={f} />

      <div className="v-kpis">
        <Kpi label="Consumo de eletricidade" scope={month} value={num(n('consumo_gwh'))} unit="GWh"
          delta={{ text: `${signed(n('consumo_var_pct'))}% face a ${lastYear}`, tone: 'neutral' }}
          note={`Corrigido de temperatura e dias úteis: ${signed(n('consumo_var_corrigida_pct'))}%`} />
        <Kpi label="Renováveis no abastecimento" scope={month} value={pct(n('renovavel_pct_abastecimento'))}
          delta={{ text: `${lastYear}: ${pct(n('renovavel_pct_abastecimento_ano_anterior'))}`, tone: 'neutral' }}
          note={`Não renovável ${pct(n('nao_renovavel_pct_abastecimento'))} · saldo importador ${pct(n('saldo_importador_pct_abastecimento'))}`} />
        <Kpi label="Fonte que mais cresceu" scope={`Face a ${lastYear}`} value={factStr(f, 'fonte_maior_crescimento')}
          delta={{ text: `${signed(n('fonte_maior_crescimento_var_pct'))}%`, tone: 'good' }}
          note={`Eólica ${num(n('eolica_gwh'))} · hídrica ${num(n('hidrica_gwh'))} · solar ${num(n('solar_gwh'))} GWh`} />
        <Kpi label="Preço médio do mercado diário" scope={month} value={num(n('preco_medio_eur_mwh'), 2)} unit="€/MWh"
          delta={{ text: `${lastYear}: ${num(n('preco_medio_ano_anterior_eur_mwh'), 2)} €/MWh`, tone: 'warn' }}
          note={`Vazio ${num(n('preco_vazio_eur_mwh'), 2)} · fora do vazio ${num(n('preco_fora_vazio_eur_mwh'), 2)} €/MWh`} />
        <Kpi label="Separação de mercado com Espanha" scope={month} value={pct(n('separacao_mercado_pct'))} unit=" do tempo"
          delta={{ text: `Espanha: ${num(n('preco_espanha_eur_mwh'), 2)} €/MWh de média`, tone: 'neutral' }}
          note={`Capacidade de interligação: importação ${num(n('capacidade_importacao_mw'))} MW, exportação ${num(n('capacidade_exportacao_mw'))} MW`} />
        <Kpi label="Consumo de gás" scope={month} value={num(n('consumo_gas_gwh'))} unit="GWh"
          delta={{ text: `${signed(n('consumo_gas_var_pct'))}% face a ${lastYear}`, tone: 'neutral' }}
          note={`Produção de eletricidade ${signed(n('consumo_gas_para_eletricidade_var_pct'))}% · convencional ${signed(n('consumo_gas_convencional_var_pct'))}%`} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="Abastecimento por fonte, dia a dia" sub={`${month} · GWh por dia, com o consumo`} ask="mix-mes"
          legend={<Legend items={[
            { label: 'Hídrica', color: C.hidrica }, { label: 'Eólica', color: C.eolica }, { label: 'Solar', color: C.solar }, { label: 'Biomassa', color: C.biomassa },
            { label: 'Gás natural', color: C.gas }, { label: 'Outra térmica', color: C.outra }, { label: 'Saldo importador', color: C.importacao }, { label: 'Consumo', ink: true },
          ]} />}>
          <MonthMixChart data={m.dias} />
        </ChartCard>

        <ChartCard title="Preço médio diário e separação de mercado" sub={`${month} · €/MWh e % dos quartos de hora com preços diferentes`} ask="precos-mes"
          legend={<Legend items={[{ label: 'Portugal', color: C.pt }, { label: 'Espanha', color: C.es, dash: true }, { label: 'Separação de mercado (%)', color: C.anterior }]} />}
          foot="Nos dias sem separação os dois preços coincidem e a linha de Espanha fica por baixo da de Portugal.">
          <MonthPriceChart data={m.dias} />
        </ChartCard>

        <ChartCard title={`Cada fonte face a ${lastYear}`} sub="GWh no mês"
          legend={<Legend items={[{ label: month, color: C.atual }, { label: lastYear, color: C.anterior }]} />}>
          <SourcesCompareChart data={m.fontes} />
        </ChartCard>

        <ChartCard wide title="Gás por segmento, dia a dia" sub={`${month} · GWh por dia`} ask="gas-mes"
          legend={<Legend items={[{ label: 'Segmento convencional', color: C.hidrica }, { label: 'Produção de eletricidade', color: C.gas }]} />}
          foot={`Origem do gás em ${monthName}: ${m.origem_gas.map(o => `${o.origem} ${pct(o.pct)}`).join(' · ')}.`}>
          <MonthGasChart data={m.dias} />
        </ChartCard>

        <section className="v-card v-checks">
          <header className="v-card-head">
            <div>
              <h3 className="v-card-title">{allOk ? 'Os números deste portal coincidem com os da REN' : 'Verificação com as estatísticas da REN'}</h3>
              <p className="v-card-sub">Calculado no Snowflake a partir do Data Hub e comparado com o comunicado da REN de 2 de dezembro de 2026, em cada atualização</p>
            </div>
          </header>
          <table>
            <thead><tr><th>Indicador</th><th>Publicado pela REN</th><th>Calculado</th><th aria-label="Resultado" /></tr></thead>
            <tbody>
              {m.verificacao.map(c => (
                <tr key={c.nome}>
                  <td>{checkLabel(c.nome, monthName)}</td>
                  <td>{checkValue(c.nome, c.publicado)}</td>
                  <td>{checkValue(c.nome, c.calculado)}</td>
                  <td>{c.ok ? <CircleCheck size={16} className="is-ok" aria-label="Coincide" /> : <CircleX size={16} className="is-bad" aria-label="Diferente" />}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </section>
      </div>
      <Provenance doc={doc} extra="Percentagens do abastecimento pelo método da REN: renováveis + não renováveis + saldo importador." />
    </div>
  );
}
