import { useGnl } from '../../data/store';
import { factNum, mesNome, num, pct, signed } from '../../data/fmt';
import { SharesChart, TrucksMonthChart, TrucksYearChart } from '../../charts/gnl';
import { C } from '../../charts/scale';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const signedPct = (v: number | null) => (v == null ? '—' : `${signed(v)}%`);

export default function Cisternas() {
  const s = useGnl();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const t = s.data;
  const page = t.paginas.cisternas;
  const f = page.factos;
  const pub = (id: string) => t.factos_publicados.find(x => x.id === id);
  const month = t.meses[t.meses.length - 1];
  const y = Number(month.m.slice(0, 4));
  const scope = `Janeiro a ${mesNome(month.m)} de ${y}`;
  const y25 = t.anual.find(a => a.ano === 2025);
  const dt = pub('GNL_CISTERNAS_2025'), ri = pub('GNL_CISTERNAS_RI_2025'), mad = pub('GNL_MADEIRA_2025'), twh = pub('GNL_CISTERNAS_TWH_2025');
  const late = pub('GNL_ATRASO_CISTERNAS_2025'), bays = pub('GNL_BAIAS'), baysM3 = pub('GNL_BAIAS_M3H');
  const causes = [
    { label: 'Indisponibilidade das baías', pct: pub('GNL_ATRASO_BAIAS_2025')?.valor ?? 0 },
    { label: 'Arrefecimento das cisternas', pct: pub('GNL_ATRASO_ARREFECIMENTO_2025')?.valor ?? 0 },
    { label: 'Indisponibilidade de operação', pct: pub('GNL_ATRASO_OPERACAO_2025')?.valor ?? 0 },
  ];
  const fill = t.tempos.find(x => x.ano === 2025 && x.indicador.startsWith('Tempo médio efetivo de enchimento'));
  const fillDelay = t.tempos.find(x => x.ano === 2025 && x.indicador.startsWith('Tempo médio de atraso de enchimento'));
  const recent = t.meses.slice(-36);
  const checks = t.verificacao.filter(c => c.pagina === 'Expedição por cisterna');
  const discrepancies = t.discrepancias.filter(d => d.pagina === 'terminal-gnl/cisternas');
  const sources = t.fontes.filter(x => ['DT25', 'QSG25', 'RI25', 'PDIRG'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={t.meta}>Cisternas de GNL carregadas em Sines até {mesNome(month.m)} de {y}, do quadro mensal da REN desde 2010</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Cisternas carregadas no ano" scope={scope} value={num(factNum(f, 'cisternas_no_ano_n'))}
          delta={{ text: `${signedPct(factNum(f, 'cisternas_no_ano_var_pct'))} face ao mesmo período de ${y - 1}`, tone: 'neutral' }}
          note={`${num(factNum(f, 'cisternas_no_mes_n'))} em ${mesNome(month.m)} · ${num(factNum(f, 'cisternas_no_ano_anterior_n'))} de janeiro a ${mesNome(month.m)} de ${y - 1}`} />
        <Kpi label="Energia expedida por cisterna" scope={scope} value={num(factNum(f, 'energia_expedida_por_cisterna_no_ano_gwh'))} unit="GWh"
          delta={{ text: `${num(factNum(f, 'energia_expedida_por_cisterna_no_ano_anterior_gwh'))} GWh no mesmo período de ${y - 1}`, tone: 'neutral' }}
          note="Para as unidades autónomas de gaseificação (UAG), fora da rede de gasodutos" />
        <Kpi label="Carga média por cisterna" scope={`${scope} · cálculo nosso`} value={num(factNum(f, 'carga_media_por_cisterna_no_ano_mwh_calculado'))} unit="MWh"
          delta={{ text: y25?.mwh_por_cisterna != null ? `${num(y25.mwh_por_cisterna)} MWh em 2025` : '—', tone: 'neutral' }}
          note="A energia expedida a dividir pelo número de cisternas" />
        <Kpi label="Cisternas em 2025" scope="Dados Técnicos e ERSE" value={num(dt?.valor)}
          delta={{ text: ri ? `O Relatório Integrado dá ${num(ri.valor)}` : '—', tone: 'neutral' }}
          note={twh && mad ? <>{num(twh.valor, 1)} TWh, dos quais {num(mad.valor, 1)} TWh para a Madeira <SourceLink url={twh.url} /></> : undefined} />
        <Kpi label="Enchimentos com atraso" scope="2025 · ERSE" value={pct(late?.valor, 0)}
          delta={{ text: `Mais de duas horas a encher; ${pct(causes[0].pct, 0)} por indisponibilidade das baías`, tone: 'neutral' }}
          note={late ? <>Percentagem igual à de 2024 <SourceLink url={late.url} /></> : undefined} />
        <Kpi label="Tempo médio de enchimento" scope="2025 · ERSE" value={fill?.tempo ?? '—'} unit="h:min:s"
          delta={{ text: fillDelay ? `Atraso médio: ${fillDelay.tempo}` : '—', tone: 'neutral' }}
          note={bays && baysM3 ? <>{num(bays.valor)} baías de enchimento, {num(baysM3.valor)} m3/h de GNL no total <SourceLink url={bays.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="Cisternas carregadas, mês a mês" ask="cisternas" sub={`Últimos 36 meses até ${mesNome(month.m)} de ${y}`}
          foot={twh && mad ? `As cisternas levam o GNL de Sines por estrada, para fora da rede de gasodutos. Dos ${num(twh.valor, 1)} TWh de 2025, ${num(mad.valor, 1)} TWh destinaram-se à Madeira, segundo os Dados Técnicos.` : undefined}>
          <TrucksMonthChart data={recent} />
        </ChartCard>

        <ChartCard title="Cisternas por ano desde 2010" ask="cisternas-ano" sub={`${y}* de janeiro a ${mesNome(month.m)}`}
          foot={`Ano com mais cisternas desde 2010: ${factNum(f, 'ano_com_mais_cisternas_desde_2010') ?? '—'}, com ${num(factNum(f, 'cisternas_no_ano_com_mais_n'))}.`}>
          <TrucksYearChart data={t.anual} />
        </ChartCard>

        <ChartCard title="Porque se atrasaram os enchimentos em 2025" sub="Causas dos enchimentos com mais de duas horas, ponderadas, segundo a ERSE"
          foot={late ? <>Relatório da qualidade de serviço técnica do setor do gás 2025 <SourceLink url={late.url} /></> : undefined}>
          <SharesChart data={causes} color={C.ap} />
        </ChartCard>

        <ChecksCard title="As cisternas coincidem com os Dados Técnicos e a ERSE" checks={checks}
          sub="O quadro mensal do terminal comparado com os relatórios de 2025 e com os dias do Data Hub" />
        <DiscrepancyCard title="As cisternas de 2025, nos relatórios" items={discrepancies} />
      </div>
      <AreaProvenance meta={t.meta} sources={sources} datahub />
    </div>
  );
}
