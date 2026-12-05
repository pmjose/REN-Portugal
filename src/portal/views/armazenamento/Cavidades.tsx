import { useArmazenamento } from '../../data/store';
import { factNum, factStr, num } from '../../data/fmt';
import { CavitiesChart, CavitiesHistoryChart } from '../../charts/gnl';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

export default function Cavidades() {
  const s = useArmazenamento();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const a = s.data;
  const page = a.paginas.cavidades;
  const f = page.factos;
  const pub = (id: string) => a.factos_publicados.find(x => x.id === id);
  const n = pub('ARM_CAVIDADES'), capP = pub('ARM_CAPACIDADE_PDIRG'), capR = pub('ARM_CAPACIDADE_RI'), volDt = pub('ARM_VOLUME_DT'), volP = pub('ARM_VOLUME_PDIRG');
  const novas = pub('ARM_NOVAS_TWH'), futura = pub('ARM_CAPACIDADE_FUTURA'), periodo = pub('ARM_NOVAS_PERIODO'), prazo = pub('ARM_NOVAS_PRAZO');
  const inv = pub('ARM_NOVAS_INVESTIMENTO'), cushion = pub('ARM_CUSHION');
  const lastYear = factNum(f, 'ultimo_ano_do_quadro');
  const checks = a.verificacao.filter(c => c.pagina === 'Cavidades do Carriço');
  const discrepancies = a.discrepancias.filter(d => d.pagina === 'armazenamento/cavidades');
  const sources = a.fontes.filter(x => ['PDIRG', 'RI25', 'DT25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={a.meta} published>As cavidades do Carriço no PDIRG 2026-2035 (fim de 2024) e no quadro da rede da REN até {lastYear ?? '—'}</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Cavidades em operação" scope="Fim de 2024 · PDIRG 2026-2035" value={num(n?.valor)}
          delta={{ text: `${num(factNum(f, 'cavidades_em_2013_n'))} até 2013, ${num(factNum(f, 'cavidades_em_2014_n'))} em 2014`, tone: 'neutral' }}
          note={n ? <>Seis desde {factNum(f, 'primeiro_ano_com_seis_cavidades') ?? '—'}, no quadro da rede do Data Hub <SourceLink url={n.url} /></> : undefined} />
        <Kpi label="Capacidade das seis cavidades" scope="PDIRG 2026-2035" value={num(capP?.valor)} unit="GWh"
          delta={{ text: capR ? `O Relatório Integrado dá ${num(capR.valor)} GWh` : '—', tone: 'neutral' }}
          note={capP && capR ? <>Os dois para o mesmo volume <SourceLink url={capP.url} /> <SourceLink url={capR.url} /></> : undefined} />
        <Kpi label="Maior cavidade" scope="PDIRG 2026-2035" value={factStr(f, 'maior_cavidade') || '—'} unit={`${num(factNum(f, 'maior_cavidade_gwh'))} GWh`}
          delta={{ text: `A menor, ${factStr(f, 'menor_cavidade')}: ${num(factNum(f, 'menor_cavidade_gwh'))} GWh`, tone: 'neutral' }} />
        <Kpi label="Volume de armazenamento" scope={`Quadro da rede do Data Hub, fim de ${lastYear ?? '—'}`} value={num(factNum(f, 'volume_no_ultimo_ano_mm3'))} unit="Mm3"
          delta={{ text: volP ? `O PDIRG e o Relatório Integrado dão ${num(volP.valor, 1)} Mm3` : '—', tone: 'neutral' }}
          note={volDt ? <>{num(factNum(f, 'volume_em_2013_mm3'))} Mm3 até 2013 <SourceLink url={volDt.url} /></> : undefined} />
        <Kpi label="Duas novas cavidades previstas" scope={periodo ? '2031 a 2035, se o Concedente decidir' : 'PDIRG 2026-2035'} value={`+${num(novas?.valor, 1)}`} unit="TWh"
          delta={{ text: futura ? `A capacidade passaria a ${num(futura.valor)} GWh` : '—', tone: 'neutral' }}
          note={prazo ? <>Pelo menos {num(prazo.valor)} anos entre a decisão de investimento e a operação <SourceLink url={prazo.url} /></> : undefined} />
        <Kpi label="Investimento previsto" scope="Custos diretos externos · PDIRG" value={num(inv?.valor, 1)} unit="M€"
          delta={{ text: 'Sem o cushion gas', tone: 'neutral' }}
          note={cushion ? <>Cerca de {num(cushion.valor)} Mm3(n) de cushion gas por cavidade nova, gás que fica nas cavidades <SourceLink url={cushion.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="A capacidade de cada cavidade" ask="cavidades" sub="GWh no fim de 2024, segundo o PDIRG 2026-2035 (Quadro 2-4)"
          foot={capP ? <>As seis somam {num(capP.valor)} GWh <SourceLink url={a.cavidades[0]?.url ?? capP.url} /></> : undefined}>
          <CavitiesChart data={a.cavidades} />
        </ChartCard>

        <ChartCard title="Cavidades e volume desde 2010" ask="cavidades-historia" sub="No fim de cada ano, do quadro da rede da REN no Data Hub"
          legend={<Legend items={[{ label: 'Cavidades', color: C.carrico }, { label: 'Volume de armazenamento (Mm3)', ink: true }]} />}
          foot={`De ${num(factNum(f, 'cavidades_em_2013_n'))} para ${num(n?.valor)} cavidades em 2014 e 2015; o volume passou de ${num(factNum(f, 'volume_em_2013_mm3'))} para ${num(factNum(f, 'volume_no_ultimo_ano_mm3'))} Mm3.`}>
          <CavitiesHistoryChart data={a.infraestrutura} />
        </ChartCard>

        <ChecksCard title="As cavidades somam o total publicado" checks={checks}
          sub="As seis capacidades do PDIRG somadas e comparadas com o seu total, e o número de cavidades com o quadro da rede do Data Hub" />
        <DiscrepancyCard title="A capacidade do Carriço, nos relatórios" items={discrepancies} />
      </div>
      <AreaProvenance meta={a.meta} sources={sources} />
    </div>
  );
}
