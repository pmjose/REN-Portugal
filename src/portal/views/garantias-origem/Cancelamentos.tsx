import { useGarantiasOrigem } from '../../data/store';
import { num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';
import { GO_YEARS, mgo } from './go';

const HOLDERS = [{ key: 'cur', label: 'Pelo CUR', color: C.gas }, { key: 'outros', label: 'Por outros titulares', color: C.hidrica }];

export default function Cancelamentos() {
  const s = useGarantiasOrigem();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.cancelamentos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const out = pub('GO_EEGO_2025_CANCELAMENTO_OUTROS'), cur = pub('GO_EEGO_2025_CANCELAMENTO_CUR'), exp = pub('GO_EEGO_2025_EXPIRADAS'), aib = pub('GO_AIB_PT_CONSUMO_NAO_RASTREADO_2025_PCT');
  const flow = (f: string, ano: number) => mgo(d.fluxos.find(x => x.fluxo === f && x.ano === ano)?.go);
  const holders = GO_YEARS.map(y => ({ label: y.label, cur: flow('Cancelamento pelo CUR', y.ano), outros: flow('Cancelamento por outros titulares', y.ano) }));
  const expired = GO_YEARS.map(y => ({ label: y.label, v: flow('Expiradas', y.ano) }));
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'garantias-origem/cancelamentos');
  const sources = d.fontes.filter(x => ['EEGO_STAT', 'ENSE_EEGO25', 'AIB_RM25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>As garantias de origem usadas para provar a origem da energia fornecida, e as que expiraram, de 2024 a novembro de 2026</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Canceladas por outros titulares" scope="2025" value={num(out?.valor)} unit="GO"
          delta={{ text: `${num(pub('GO_EEGO_2024_CANCELAMENTO_OUTROS')?.valor)} GO em 2024`, tone: 'neutral' }}
          note={out ? <>Estatística mensal da EEGO <SourceLink url={out.url} /></> : undefined} />
        <Kpi label="Canceladas pelo CUR" scope="2025 · comercializador de último recurso" value={num(cur?.valor)} unit="GO"
          delta={{ text: `${num(pub('GO_EEGO_2024_CANCELAMENTO_CUR')?.valor)} GO em 2024`, tone: 'neutral' }}
          note={cur ? <>Estatística mensal da EEGO <SourceLink url={cur.url} /></> : undefined} />
        <Kpi label="Garantias de origem expiradas" scope="2025" value={num(exp?.valor)} unit="GO"
          delta={{ text: `${num(pub('GO_EEGO_2024_EXPIRADAS')?.valor)} GO em 2024`, tone: 'neutral' }}
          note={exp ? <>Expiradas 18 meses depois da produção. EEGO <SourceLink url={exp.url} /></> : undefined} />
        <Kpi label="Consumo sem garantias de origem" scope="2025 · Portugal" value={pct(aib?.valor, 2)}
          delta={{ text: 'Consumo de eletricidade não coberto por garantias de origem', tone: 'neutral' }}
          note={aib ? <>AIB, European Residual Mixes 2025 <SourceLink url={aib.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As garantias canceladas, por titular" ask="go-cancelamentos" sub="Milhões de GO por ano, arredondados: o CUR e os outros titulares"
          legend={<Legend items={HOLDERS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Segundo a ENSE, uma garantia pode ser transferida durante 12 meses depois do fim do período de produção e cancelada até 18 meses depois <SourceLink url={`${d.fontes.find(x => x.id === 'ENSE_EEGO25')?.url ?? ''}#page=8`} />. Estatística mensal da EEGO <SourceLink url={out?.url ?? ''} /></>}>
          <GroupedChart data={holders} series={HOLDERS} unit="milhões de GO" digits={2} />
        </ChartCard>

        <ChartCard title="As garantias que expiraram" ask="go-expiradas" sub="Milhões de GO por ano, arredondados"
          foot={<>Estatística mensal da EEGO <SourceLink url={exp?.url ?? ''} /></>}>
          <GroupedChart data={expired} series={[{ key: 'v', label: 'Expiradas', color: C.anterior }]} unit="milhões de GO" digits={2} height={240} />
        </ChartCard>

        <DiscrepancyCard title="As garantias canceladas em 2025, em duas fontes" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
