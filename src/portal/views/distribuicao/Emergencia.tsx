import { useDistribuicao } from '../../data/store';
import { factNum, factStr, num, pct } from '../../data/fmt';
import { ContinuityChart, RankingChart, YearsChart } from '../../charts/distribuicao';
import { C, finite } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

// The operators with more than 100 000 clients, for which ERSE checks the duration standards.
const BIG = ['REN Portgás', 'Lisboagás', 'Lusitaniagás', 'Setgás'];

export default function Emergencia() {
  const s = useDistribuicao();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.emergencia;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const kpi = (k: string, y: number) => d.indicadores.find(i => i.chave === k && i.ano === y)?.valor ?? null;
  const years = [2021, 2022, 2023, 2024, 2025].map(y => ({ ano: y, valor: kpi('EMERGENCIAS', y) ?? 0, linha: kpi('TEMPO_EMERGENCIAS', y) }));
  const cont = [2022, 2023, 2024, 2025].map(y => {
    const r: Record<string, number> = { ano: y };
    for (const o of BIG) r[o] = d.continuidade.find(c => c.ord === o && c.ano === y && c.indicador === 'MINUTOS_POR_CLIENTE')?.valor ?? 0;
    return r as { ano: number } & Record<string, number>;
  });
  const ranking = d.ranking.filter(r => r.indicador === 'EMERGENCIAS_60_MIN');
  const e60 = pub('DIST_EMERG_60_PCT'), padrao = pub('DIST_EMERG_PADRAO'), rec = pub('DIST_RECLAMACOES'), inc = pub('DIST_INCIDENTE_CLIENTES'), intr = pub('DIST_INTERRUPCOES');
  const checks = d.verificacao.filter(c => c.pagina === 'Emergência e assistência');
  const sources = d.fontes.filter(x => ['RI25', 'PQS25', 'QSC25', 'QSG25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>Emergências, interrupções e reclamações na rede da REN Portgás de 2021 a 2025</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Chegada às emergências até 60 minutos" scope="2025 · ERSE" value={pct(e60?.valor, 1)}
          delta={{ text: `${num(factNum(f, 'posicao_entre_os_operadores_n'))}.º de ${num(factNum(f, 'operadores_n'))} operadores · padrão de ${num(padrao?.valor)}%`, tone: 'neutral' }}
          note={e60 ? <>{pct(factNum(f, 'chegada_ate_60_minutos_no_conjunto_dos_operadores_pct'), 1)} no conjunto dos operadores <SourceLink url={e60.url} /></> : undefined} />
        <Kpi label="Tempo médio de resposta" scope="Emergências, 2025 · Relatório Integrado" value={num(factNum(f, 'tempo_medio_de_resposta_as_emergencias_2025_min'), 1)} unit="min"
          delta={{ text: `${num(factNum(f, 'tempo_medio_de_resposta_as_emergencias_2024_min'), 1)} min em 2024`, tone: 'neutral' }}
          note={`${num(factNum(f, 'emergencias_2025_n'))} emergências e ${num(factNum(f, 'chamadas_para_a_linha_de_emergencia_2025_n'))} chamadas para a linha de emergência e avarias`} />
        <Kpi label="Interrupções de fornecimento" scope="2025 · REN Portgás" value={num(intr?.valor)}
          delta={{ text: `${num(factNum(f, 'clientes_interrompidos_2025_n'))} clientes interrompidos, segundo a ERSE`, tone: 'neutral' }}
          note={intr ? <>{num(factNum(f, 'interrupcoes_por_1000_clientes_2025_n'), 2)} por 1 000 clientes <SourceLink url={intr.url} /></> : undefined} />
        <Kpi label="Duração média de cada interrupção" scope="2025 · ERSE" value={num(factNum(f, 'minutos_por_interrupcao_2025_min'), 0)} unit="min"
          delta={{ text: `${num(factNum(f, 'minutos_por_interrupcao_2024_min'), 0)} min em 2024`, tone: 'neutral' }}
          note="Em 2025 todas foram não controláveis acidentais; não houve interrupções controláveis" />
        <Kpi label="Maior incidente do ano" scope={factStr(f, 'maior_incidente_texto') || '2025'} value={num(inc?.valor)} unit="clientes"
          delta={{ text: `Durante ${num(factNum(f, 'maior_incidente_min'))} minutos`, tone: 'neutral' }}
          note={inc ? <>Uma retroescavadora danificou uma tubagem durante obras de saneamento <SourceLink url={inc.url} /></> : undefined} />
        <Kpi label="Reclamações" scope="2025 · REN Portgás" value={num(rec?.valor)}
          delta={{ text: `${num(factNum(f, 'reclamacoes_respondidas_no_prazo_n'))} respondidas até ${num(factNum(f, 'prazo_de_resposta_dias_uteis'))} dias úteis`, tone: 'neutral' }}
          note={rec ? <>{num(factNum(f, 'reclamacoes_2024_n'))} em 2024 <SourceLink url={rec.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Emergências e tempo de resposta, 2021 a 2025" ask="emergencias-anos" sub="Emergências no ano (barras) e tempo médio de resposta em minutos (linha)"
          legend={<Legend items={[{ label: 'Emergências', color: C.alerta }, { label: 'Tempo médio de resposta (min)', ink: true }]} />}
          foot={<>Relatório Integrado 2025, linha de emergência e avarias <SourceLink url={d.indicadores.find(i => i.chave === 'EMERGENCIAS')?.url ?? ''} /></>}>
          <YearsChart data={years} unit="emergências" barName="Emergências" lineName="Tempo médio de resposta" lineUnit="min" color={C.alerta} />
        </ChartCard>

        <ChartCard title="Chegada às emergências em 60 minutos, por operador" sub="% das emergências de 2025, segundo a ERSE"
          foot={<>ERSE, qualidade de serviço comercial 2025 <SourceLink url={ranking[0]?.url ?? ''} /></>}>
          <RankingChart data={ranking.map(r => ({ ord: r.ord, pct: r.pct, cumpre: r.cumpre }))} standards={finite([padrao?.valor])} label="Chegada até 60 minutos" />
        </ChartCard>

        <ChartCard wide title="Minutos sem gás por cliente nos quatro maiores operadores" ask="continuidade" sub="Duração média das interrupções por cliente, 2022 a 2025, segundo a ERSE"
          legend={<Legend items={BIG.map(o => ({ label: o, color: o === 'REN Portgás' ? C.gas : o === 'Lisboagás' ? C.media : o === 'Lusitaniagás' ? C.backtest : C.ap }))} />}
          foot={<>Os operadores com mais de 100 000 clientes, a que a ERSE aplica os padrões de duração; a soma dos tipos de interrupção de cada um. Relatório da qualidade de serviço técnica 2025, Quadro A-4 <SourceLink url={`${d.fontes.find(x => x.id === 'QSG25')?.url ?? ''}#page=93`} /></>}>
          <ContinuityChart data={cont} operators={BIG} unit="minutos por cliente" />
        </ChartCard>

        <ChecksCard title="As emergências coincidem com a ERSE" checks={checks}
          sub="Os números da REN Portgás recalculados e comparados com a ERSE e com o Relatório Integrado" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
