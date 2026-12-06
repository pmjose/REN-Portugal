import { MessageSquareText } from 'lucide-react';
import { useDoc } from '../../data/store';
import { addDays, dia, diaSemana, factNum, factStr, num, pct, signed } from '../../data/fmt';
import { ForecastChart, GasChart, MixChart, PriceChart } from '../../charts/hoje';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { AgentStrip, BriefCard, ChartCard, Freshness, Kpi, Provenance, ViewLoading, type Tone } from '../kit';
import { useCowork } from '../../state';

const FEATURE: Record<string, string> = {
  HOLIDAY: 'Feriados', HDD: 'Frio (graus-dia de aquecimento)', DOW: 'Dia da semana', FESTIVE: 'Época festiva', TMEAN: 'Temperatura média', CDD: 'Calor (graus-dia de arrefecimento)',
};

export default function Hoje() {
  const s = useDoc();
  const { show } = useCowork();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const doc = s.data;
  const h = doc.hoje;
  const f = h.factos;
  const n = (k: string) => factNum(f, k);
  const day = doc.meta.dia;
  // REN publishes the gas day later than the electricity day: the gas KPIs say which day they are.
  const gasDay = doc.meta.dia_gas ?? day;
  const lastYear = addDays(day, -364);
  const model = doc.modelos.find(m => m.modelo === 'REN_DEMAND_FORECAST');
  const pricePoints = h.precos.filter(p => p.pt != null).length;
  const windLow = (n('eolica_gwh') ?? 0) < 0.5 * (n('eolica_mediana_mes_gwh') ?? 0);
  const priceHigh = (n('preco_medio_eur_mwh') ?? 0) > (n('preco_p95_365d_eur_mwh') ?? Infinity);
  const cover = n('gnl_dias_cobertura');
  const coverTone: Tone = cover == null ? 'neutral' : cover < 5 ? 'bad' : cover < 7 ? 'warn' : 'good';
  const fcFirst = h.previsao.find(p => p.prev != null)?.d ?? addDays(day, 1);
  const fcLast = [...h.previsao].reverse().find(p => p.prev != null)?.d ?? addDays(day, 28);
  const totalImp = doc.importancia.reduce((a, x) => a + x.peso, 0);

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <Freshness doc={doc} scope="hoje" />
        <button type="button" className="v-cowork-btn" onClick={show}><MessageSquareText size={16} aria-hidden />Perguntar ao CoWork</button>
      </div>

      <BriefCard label={`Briefing de ${diaSemana(day)}`} briefing={h.briefing} facts={f} />

      <div className="v-kpis">
        <Kpi label="Consumo de eletricidade" scope={diaSemana(day)} value={num(n('consumo_gwh'))} unit="GWh"
          delta={{ text: `${signed(n('consumo_var_pct'))}% face a ${dia(lastYear)} de 2025`, tone: 'neutral' }}
          note={`Corrigido de temperatura: ${num(n('consumo_corrigido_gwh'))} GWh`} />
        <Kpi label="Renováveis no abastecimento" scope={diaSemana(day)} value={pct(n('renovavel_pct_abastecimento'))}
          delta={{ text: `Eólica: ${num(n('eolica_gwh'))} GWh, para ${num(n('eolica_mediana_mes_gwh'))} GWh num dia normal deste mês`, tone: windLow ? 'warn' : 'neutral' }}
          note={`Hídrica ${num(n('hidrica_gwh'))} · solar ${num(n('solar_gwh'))} · biomassa ${num(n('biomassa_gwh'))} GWh`} />
        <Kpi label="Saldo importador" scope={diaSemana(day)} value={pct(n('saldo_importador_pct_abastecimento'))}
          delta={{ text: `${num(n('saldo_importador_gwh'))} GWh de ${num(n('abastecimento_gwh'))} GWh de abastecimento`, tone: 'neutral' }}
          note={`Gás natural: ${num(n('gas_natural_gwh'))} GWh · não renovável ${pct(n('nao_renovavel_pct_abastecimento'))}`} />
        <Kpi label="Preço do mercado diário" scope={`Para ${diaSemana(f.dia_precos as string)}`} value={num(n('preco_medio_eur_mwh'), 2)} unit="€/MWh"
          delta={{ text: `${signed(n('preco_vs_media_30d_pct'))}% face à média de 30 dias (${num(n('preco_media_30d_eur_mwh'), 2)})`, tone: priceHigh ? 'warn' : 'neutral' }}
          note={`Máximo ${num(n('preco_maximo_eur_mwh'), 2)} · percentil 95 do último ano ${num(n('preco_p95_365d_eur_mwh'), 2)}`} />
        <Kpi label="Consumo de gás" scope={diaSemana(gasDay)} value={num(n('gas_consumo_gwh'))} unit="GWh"
          delta={{ text: `${signed(n('gas_consumo_var_pct'))}% face a ${dia(lastYear)} de 2025`, tone: 'neutral' }}
          note={`Para produção de eletricidade: ${num(n('gas_mercado_eletrico_gwh'))} GWh (${num(n('gas_mercado_eletrico_mesmo_dia_2025_gwh'))} em 2025)`} />
        <Kpi label="GNL em Sines" scope={diaSemana(gasDay)} value={pct(n('gnl_existencias_pct'))}
          delta={{ text: `${num(cover, 1)} dias de cobertura ao ritmo de saída atual`, tone: coverTone }}
          note={`Última descarga a ${factStr(f, 'gnl_ultima_descarga_inicio_texto')}: ${num(n('gnl_ultima_descarga_gwh'))} GWh · Carriço ${pct(n('carrico_pct'))}`} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="Produção e consumo, quarto de hora a quarto de hora" sub={`${diaSemana(day)} · potência média em MW, por fonte, com o saldo de importação`} ask="mix"
          legend={<Legend items={[
            { label: 'Hídrica', color: C.hidrica }, { label: 'Eólica', color: C.eolica }, { label: 'Solar', color: C.solar }, { label: 'Biomassa', color: C.biomassa },
            { label: 'Gás natural', color: C.gas }, { label: 'Baterias', color: C.baterias }, { label: 'Importação', color: C.importacao },
            { label: 'Consumo', ink: true }, { label: 'Consumo com bombagem', ink: true, dash: true },
          ]} />}>
          <MixChart data={h.mix} />
        </ChartCard>

        <ChartCard title="Mercado diário: Portugal e Espanha" sub={`Para ${diaSemana(f.dia_precos as string)} · €/MWh por quarto de hora`} ask="precos"
          legend={<Legend items={[{ label: 'Portugal', color: C.pt }, { label: 'Espanha', color: C.es, dash: true }, { label: 'Percentil 95 do último ano', color: C.alerta, dash: true }, { label: 'Média dos 30 dias anteriores', color: C.media, dash: true }]} />}
          foot={pricePoints < 96 ? `A REN publicou ${pricePoints} dos 96 quartos de hora deste dia.` : undefined}>
          <PriceChart data={h.precos} p95={n('preco_p95_365d_eur_mwh')} avg30={n('preco_media_30d_eur_mwh')} />
        </ChartCard>

        <ChartCard title="GNL em Sines e armazenamento do Carriço" sub="Últimos 60 dias · existências em % e descargas de navios em GWh" ask="gas"
          legend={<Legend items={[{ label: 'GNL em Sines', color: C.gnl }, { label: 'Carriço', ink: true }, { label: 'Descarga de navios (GWh)', color: C.descarga }]} />}>
          <GasChart data={h.gas} />
        </ChartCard>

        <ChartCard wide title="Consumo de eletricidade: real e previsão Snowflake ML" ask="previsao"
          sub={`Real até ${dia(day)} · o que o modelo teria previsto nos últimos 14 dias · previsão de ${dia(fcFirst)} a ${dia(fcLast)} com intervalo de 80%`}
          legend={<Legend items={[{ label: 'Real', ink: true }, { label: 'Backtest', color: C.backtest, dash: true }, { label: 'Previsão', color: C.prev }, { label: 'Intervalo de 80%', color: C.band, band: true }, { label: 'Feriado', color: C.es, dash: true }]} />}
          foot={`Pico previsto nos próximos 14 dias: ${num(n('pico_previsto_14d_gwh'), 1)} GWh, ${factStr(f, 'pico_previsto_14d_dia_texto')}.`}>
          <div className="v-fc">
            <ForecastChart data={h.previsao} today={day} />
            {model && (
              <aside className="v-model">
                <div className="v-model-name">{model.modelo}</div>
                <div className="v-model-algo">{model.algoritmo}</div>
                <dl>
                  <div><dt>Erro médio (MAPE)</dt><dd>{num(model.mape_pct, 1)}%</dd></div>
                  <div><dt>Cobertura do intervalo de 80%</dt><dd>{pct(model.cobertura_pct)}</dd></div>
                  <div><dt>Dias de treino</dt><dd>{num(model.dias_treino)}</dd></div>
                </dl>
                <div className="v-model-sub">Peso das variáveis externas</div>
                <ul className="v-imp">
                  {doc.importancia.map(x => (
                    <li key={x.variavel}><span>{FEATURE[x.variavel] ?? x.variavel}</span><i style={{ width: `${(100 * x.peso) / (doc.importancia[0]?.peso || 1)}%` }} /><b>{num(100 * x.peso, 1)}%</b></li>
                  ))}
                </ul>
                <p className="v-model-note">Somam {num(100 * totalImp, 0)}% da importância; o resto vem do próprio histórico do consumo (tendência e sazonalidade). Backtest em 4 janelas.</p>
              </aside>
            )}
          </div>
        </ChartCard>
      </div>

      <h3 className="v-section-title">Os agentes</h3>
      <AgentStrip agents={doc.agentes} alerts={doc.alertas} compact />
      <Provenance doc={doc} />
    </div>
  );
}
