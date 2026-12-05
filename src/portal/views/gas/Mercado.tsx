import { useGas } from '../../data/store';
import { factNum, factStr, mes, mesNome, num, signed } from '../../data/fmt';
import { GasImbalanceChart, GasPriceChart, GasVolumeChart } from '../../charts/gas';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const signedPct = (v: number | null) => (v == null ? '—' : `${signed(v)}%`);
const daysIn = (iso: string) => new Date(Number(iso.slice(0, 4)), Number(iso.slice(5, 7)), 0).getDate();

export default function Mercado() {
  const s = useGas();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const g = s.data;
  const page = g.paginas.mercado;
  const f = page.factos;
  const pub = (id: string) => g.factos_publicados.find(x => x.id === id);
  const mk = g.mercado_mensal;
  const last = mk[mk.length - 1];
  const y = Number(last.m.slice(0, 4));
  const ytd = factNum(f, 'gas_transacionado_portugal_acumulado_ano_mwh');
  const ytd1 = factNum(f, 'gas_transacionado_portugal_acumulado_ano_anterior_mwh');
  const corr = factNum(f, 'correlacao_mensal_preco_gas_eletricidade_desde_marco_2021_calculada');
  const buyN = pub('COMPENSACAO_COMPRA_N'), sellN = pub('COMPENSACAO_VENDA_N'), buy = pub('COMPENSACAO_COMPRA_MWH'), sell = pub('COMPENSACAO_VENDA_MWH');
  const vipIn = pub('VIP_IMPORTACAO'), vipOut = pub('VIP_EXPORTACAO'), cmIn = pub('CAMPO_MAIOR_ENTRADA'), cmOut = pub('CAMPO_MAIOR_SAIDA');
  const vlIn = pub('VALENCA_ENTRADA'), vlOut = pub('VALENCA_SAIDA');
  const vol25 = pub('MIBGAS_VOLUME_2025'), agents = pub('MIBGAS_AGENTES_2025');
  const daily = g.mercado_diario;
  const checks = g.verificacao.filter(c => c.pagina === 'Mercado');
  const discrepancies = g.discrepancias.filter(d => d.pagina === 'sistema-gas/mercado');
  const sources = g.fontes.filter(x => ['MIBGAS', 'RI25', 'PDIRG'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={g.meta}>Mercado de gás até {mes(last.m)}: preços do Data Hub, negociação da zona portuguesa do MIBGAS desde 2021</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Preço médio do gás em Portugal" scope={mes(last.m)} value={num(last.pt, 2)} unit="€/MWh"
          delta={{ text: `Espanha ${num(last.es, 2)} €/MWh`, tone: 'neutral' }}
          note={`O mês mais caro desde 2021: ${factStr(f, 'preco_mensal_mais_alto_gas_portugal_mes_texto')}, ${num(factNum(f, 'preco_mensal_mais_alto_gas_portugal_eur_mwh'), 2)} €/MWh`} />
        <Kpi label="Gás negociado na zona portuguesa" scope={`Janeiro a ${mesNome(last.m)} de ${y}`} value={num(ytd != null ? ytd / 1000 : null)} unit="GWh"
          delta={{ text: ytd != null && ytd1 ? `${signedPct((100 * ytd) / ytd1 - 100)} face ao mesmo período de ${y - 1}` : '—', tone: 'neutral' }}
          note={vol25 ? <>Em 2025, segundo a REN: {num(vol25.valor)} MWh <SourceLink url={vol25.url} /></> : undefined} />
        <Kpi label="Dias com negócio no produto diário" scope={mes(last.m)} value={num(last.dias_negociacao_diaria)} unit={`de ${daysIn(last.m)} dias`}
          delta={{ text: `${num((last.diario_mwh ?? 0) / 1000, 1)} GWh negociados no produto diário`, tone: 'neutral' }}
          note={agents ? <>{num(agents.valor)} agentes inscritos no MIBGAS no fim de 2025 <SourceLink url={agents.url} /></> : undefined} />
        <Kpi label="Gás e eletricidade" scope="Preços mensais desde março de 2021 · cálculo nosso" value={corr != null ? num(corr, 2) : '—'} unit="correlação"
          delta={{ text: `Em ${mesNome(last.m)}: gás ${num(last.pt, 2)}, eletricidade ${num(last.eletricidade, 2)} €/MWh`, tone: 'neutral' }}
          note="Coeficiente de correlação entre as médias mensais do preço do gás e do preço da eletricidade em Portugal" />
        <Kpi label="Ações de compensação da REN" scope="2025 · Gestor Técnico Global" value={buyN && sellN ? `${num(buyN.valor)} + ${num(sellN.valor)}` : '—'} unit="compras e vendas"
          delta={{ text: buy && sell ? `${num(buy.valor)} MWh comprados, ${num(sell.valor)} MWh vendidos` : '—', tone: 'neutral' }}
          note={buy ? <>Compras e vendas de gás para equilibrar a rede de transporte <SourceLink url={buy.url} /></> : undefined} />
        <Kpi label="Capacidade de interligação" scope="VIP Ibérico" value={vipIn && vipOut ? `${num(vipIn.valor)} / ${num(vipOut.valor)}` : '—'} unit="GWh/d"
          delta={{ text: 'Importação / exportação', tone: 'neutral' }}
          note={cmIn && cmOut && vlIn && vlOut ? <>Campo Maior {num(cmIn.valor)}/{num(cmOut.valor)} e Valença do Minho {num(vlIn.valor)}/{num(vlOut.valor)} GWh/d <SourceLink url={cmIn.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="O preço do gás e o da eletricidade" ask="precos-gas" sub={`Março de 2021 a ${mes(last.m)} · média mensal, €/MWh`}
          legend={<Legend items={[{ label: 'Gás, Portugal', color: C.gas }, { label: 'Gás, Espanha', color: C.es, dash: true }, { label: 'Eletricidade, Portugal', color: C.pt }]} />}
          foot={`O preço do gás é o de referência do mercado diário do MIBGAS para a zona portuguesa, publicado pela REN no Data Hub; o da eletricidade, o do mercado diário ibérico. Correlação mensal: ${corr != null ? num(corr, 2) : '—'} (cálculo nosso).`}>
          <GasPriceChart data={mk} />
        </ChartCard>

        <ChartCard title="Quanto se negociou na zona portuguesa" ask="volumes-gas" sub="GWh por mês e produto, MIBGAS"
          legend={<Legend items={[{ label: 'Diário', color: C.pt }, { label: 'Intradiário', color: C.gas }, { label: 'Fim de semana', color: C.media }]} />}
          foot={`Dados de negociação publicados pelo MIBGAS. De janeiro a ${mesNome(last.m)} de ${y}: ${num(ytd != null ? ytd / 1000 : null, 1)} GWh.`}>
          <GasVolumeChart data={mk} />
        </ChartCard>

        {daily.length > 0 && (
          <ChartCard title="O preço do dia e os preços de desequilíbrio" sub={`Últimos 12 meses até ${mes(daily[daily.length - 1].d)} · €/MWh`}
            legend={<Legend items={[{ label: 'Preço do dia', color: C.gas }, { label: 'Entre o preço de venda e o de compra de desequilíbrio', color: C.media, band: true }]} />}
            foot="Quem fica com gás a menos na rede paga o preço de compra de desequilíbrio; quem fica com gás a mais recebe o de venda. Os dois são publicados pelo MIBGAS para a zona portuguesa e partem do preço médio ponderado dos negócios do próprio dia de gás: o preço do dia, de referência do mercado diário, pode por isso ficar fora da faixa.">
            <GasImbalanceChart data={daily} />
          </ChartCard>
        )}

        <ChecksCard title="Os preços coincidem com o MIBGAS" checks={checks}
          sub={`O preço do gás no Data Hub comparado, dia a dia, com o preço de referência do MIBGAS em ${mes(last.m)}`} />
        <DiscrepancyCard title="Onde as fontes não coincidem" items={discrepancies} />
      </div>
      <AreaProvenance meta={g.meta} sources={sources} datahub />
    </div>
  );
}
