import { useGarantiasOrigem } from '../../data/store';
import { num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';
import { goFlow, goYears, mgo } from './go';

const HOLDERS = [{ key: 'cur', label: 'Pelo CUR', color: C.gas }, { key: 'outros', label: 'Por outros titulares', color: C.hidrica }];

export default function Cancelamentos() {
  const s = useGarantiasOrigem();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.cancelamentos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const e = d.edicao, GO_YEARS = goYears(e), y1 = e.ano - 1, y2 = e.ano - 2;
  const eego = d.fontes.find(x => x.id === 'EEGO_STAT')?.url ?? '', aib = pub('GO_AIB_PT_CONSUMO_NAO_RASTREADO_2025_PCT');
  const flow = (f: string, ano: number) => mgo(d.fluxos.find(x => x.fluxo === f && x.ano === ano)?.go);
  const holders = GO_YEARS.map(y => ({ label: y.label, cur: flow('Cancelamento pelo CUR', y.ano), outros: flow('Cancelamento por outros titulares', y.ano) }));
  const expired = GO_YEARS.map(y => ({ label: y.label, v: flow('Expiradas', y.ano) }));
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'garantias-origem/cancelamentos');
  const sources = d.fontes.filter(x => ['EEGO_STAT', 'ENSE_EEGO25', 'AIB_RM25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>As garantias de origem usadas para provar a origem da energia fornecida, e as que expiraram, de {y2} a {e.mes === 12 ? e.ano : `${e.mes_nome} de ${e.ano}`}</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Canceladas por outros titulares" scope={String(y1)} value={num(goFlow(d, 'Cancelamento por outros titulares', y1))} unit="GO"
          delta={{ text: `${num(goFlow(d, 'Cancelamento por outros titulares', y2))} GO em ${y2}`, tone: 'neutral' }}
          note={<>Estatística mensal da EEGO <SourceLink url={eego} /></>} />
        <Kpi label="Canceladas pelo CUR" scope={`${y1} · comercializador de último recurso`} value={num(goFlow(d, 'Cancelamento pelo CUR', y1))} unit="GO"
          delta={{ text: `${num(goFlow(d, 'Cancelamento pelo CUR', y2))} GO em ${y2}`, tone: 'neutral' }}
          note={<>Estatística mensal da EEGO <SourceLink url={eego} /></>} />
        <Kpi label="Garantias de origem expiradas" scope={String(y1)} value={num(goFlow(d, 'Expiradas', y1))} unit="GO"
          delta={{ text: `${num(goFlow(d, 'Expiradas', y2))} GO em ${y2}`, tone: 'neutral' }}
          note={<>Expiradas 18 meses depois da produção. EEGO <SourceLink url={eego} /></>} />
        <Kpi label="Consumo sem garantias de origem" scope="2025 · Portugal" value={pct(aib?.valor, 2)}
          delta={{ text: 'Consumo de eletricidade não coberto por garantias de origem', tone: 'neutral' }}
          note={aib ? <>AIB, European Residual Mixes 2025 <SourceLink url={aib.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As garantias canceladas, por titular" ask="go-cancelamentos" sub="Milhões de GO por ano, arredondados: o CUR e os outros titulares"
          legend={<Legend items={HOLDERS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Segundo a ENSE, uma garantia pode ser transferida durante 12 meses depois do fim do período de produção e cancelada até 18 meses depois <SourceLink url={`${d.fontes.find(x => x.id === 'ENSE_EEGO25')?.url ?? ''}#page=8`} />. Estatística mensal da EEGO <SourceLink url={eego} /></>}>
          <GroupedChart data={holders} series={HOLDERS} unit="milhões de GO" digits={2} />
        </ChartCard>

        <ChartCard title="As garantias que expiraram" ask="go-expiradas" sub="Milhões de GO por ano, arredondados"
          foot={<>Estatística mensal da EEGO <SourceLink url={eego} /></>}>
          <GroupedChart data={expired} series={[{ key: 'v', label: 'Expiradas', color: C.anterior }]} unit="milhões de GO" digits={2} height={240} />
        </ChartCard>

        <DiscrepancyCard title="As garantias canceladas em 2025, em duas fontes" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
