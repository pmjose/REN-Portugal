import { useGarantiasOrigem } from '../../data/store';
import { num } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';
import { GO_YEARS, mgo } from './go';

const WAYS = [{ key: 'emissao', label: 'Pela data da emissão', color: C.hidrica }, { key: 'producao', label: 'Pelo mês de produção', color: C.eolica }];

export default function Emissao() {
  const s = useGarantiasOrigem();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.emissao;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const e25 = pub('GO_EEGO_2025_EMISSAO_TRANSACAO'), e26 = pub('GO_EEGO_2026_EMISSAO_TRANSACAO'), sol = pub('GO_EEGO_2025_EMISSAO_TRANSACAO_SOLAR'), ent = pub('GO_ENSE_2025_ENTIDADES_REGISTADAS');
  const techs = [...new Set(d.tecnologias.map(t => t.tecnologia))];
  const byTech = techs.map(t => ({ label: t, ...Object.fromEntries(GO_YEARS.map(y => [y.key, mgo(d.tecnologias.find(x => x.tecnologia === t && x.ano === y.ano)?.go)])) }));
  const flow = (f: string, ano: number) => mgo(d.fluxos.find(x => x.fluxo === f && x.ano === ano)?.go);
  const ways = GO_YEARS.map(y => ({ label: y.label, emissao: flow('Emissão', y.ano), producao: flow('Emissão pelo mês de produção', y.ano) }));
  const checks = d.verificacao.filter(c => c.pagina === 'Emissão');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'garantias-origem/emissao');
  const sources = d.fontes.filter(x => ['EEGO_STAT', 'ENSE_EEGO25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>As garantias de origem emitidas em Portugal de 2024 a novembro de 2026, por tecnologia, segundo a estatística mensal da EEGO</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Garantias de origem emitidas" scope="2025 · pela data da emissão" value={num(e25?.valor)} unit="GO"
          delta={{ text: `${num(pub('GO_EEGO_2024_EMISSAO_TRANSACAO')?.valor)} GO em 2024`, tone: 'neutral' }}
          note={e25 ? <>Estatística mensal da EEGO; 1 GO = 1 MWh <SourceLink url={e25.url} /></> : undefined} />
        <Kpi label="Emitidas em 2026" scope="Janeiro a novembro" value={num(e26?.valor)} unit="GO"
          delta={{ text: 'Até ao fim de novembro de 2026', tone: 'neutral' }}
          note={e26 ? <>Estatística mensal da EEGO, novembro de 2026 <SourceLink url={e26.url} /></> : undefined} />
        <Kpi label="Garantias de origem solar" scope="2025" value={num(sol?.valor)} unit="GO"
          delta={{ text: `${num(pub('GO_EEGO_2024_EMISSAO_TRANSACAO_SOLAR')?.valor)} GO em 2024`, tone: 'neutral' }}
          note={sol ? <>Estatística mensal da EEGO <SourceLink url={sol.url} /></> : undefined} />
        <Kpi label="Entidades registadas na EEGO" scope="2025 · segundo a ENSE" value={num(ent?.valor)} unit="entidades"
          delta={{ text: `${num(pub('GO_ENSE_2025_INSTALACOES_REGISTADAS')?.valor)} instalações de produção registadas`, tone: 'neutral' }}
          note={ent ? <>ENSE, fiscalização da EEGO de 2025 <SourceLink url={ent.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As garantias emitidas por tecnologia" ask="go-tecnologias" sub="Milhões de GO por ano, arredondados, pela data da emissão"
          legend={<Legend items={GO_YEARS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>A cogeração fóssil também recebe garantias de origem. Estatística mensal da EEGO <SourceLink url={e25?.url ?? ''} /></>}>
          <GroupedChart data={byTech} series={GO_YEARS} unit="milhões de GO" digits={2} />
        </ChartCard>

        <ChartCard title="Pela data da emissão e pelo mês de produção" ask="go-emissao-producao" sub="Milhões de GO por ano, arredondados: as mesmas garantias, contadas de duas maneiras"
          legend={<Legend items={WAYS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Pelo mês de produção, as GO da eletricidade produzida em cada mês; pela data da emissão, as emitidas em cada mês, seja qual for o mês de produção. Estatística mensal da EEGO <SourceLink url={pub('GO_EEGO_2025_EMISSAO_PRODUCAO')?.url ?? ''} /></>}>
          <GroupedChart data={ways} series={WAYS} unit="milhões de GO" digits={2} />
        </ChartCard>

        <ChecksCard title="As tecnologias somam a emissão" checks={checks} sub="Em cada ano, as cinco tecnologias face ao total emitido" />
        <DiscrepancyCard title="As garantias emitidas em 2025, em duas fontes" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
