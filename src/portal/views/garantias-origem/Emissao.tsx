import { useGarantiasOrigem } from '../../data/store';
import { num } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';
import { goCurrent, goFlow, goYears, mgo } from './go';

const WAYS = [{ key: 'emissao', label: 'Pela data da emissão', color: C.hidrica }, { key: 'producao', label: 'Pelo mês de produção', color: C.eolica }];

export default function Emissao() {
  const s = useGarantiasOrigem();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.emissao;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const e = d.edicao, GO_YEARS = goYears(e), y1 = e.ano - 1, y2 = e.ano - 2;
  const tech = (t: string, ano: number) => d.tecnologias.find(x => x.tecnologia === t && x.ano === ano)?.go;
  const eego = d.fontes.find(x => x.id === 'EEGO_STAT')?.url ?? '', ent = pub('GO_ENSE_2025_ENTIDADES_REGISTADAS');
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
        <AreaFreshness meta={d.meta} published>As garantias de origem emitidas em Portugal de {y2} a {e.mes === 12 ? e.ano : `${e.mes_nome} de ${e.ano}`}, por tecnologia, segundo a estatística mensal da EEGO</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Garantias de origem emitidas" scope={`${y1} · pela data da emissão`} value={num(goFlow(d, 'Emissão', y1))} unit="GO"
          delta={{ text: `${num(goFlow(d, 'Emissão', y2))} GO em ${y2}`, tone: 'neutral' }}
          note={<>Estatística mensal da EEGO; 1 GO = 1 MWh <SourceLink url={eego} /></>} />
        <Kpi label={`Emitidas em ${e.ano}`} scope={goCurrent(e)} value={num(goFlow(d, 'Emissão', e.ano))} unit="GO"
          delta={{ text: e.mes === 12 ? `O ano de ${e.ano} completo` : `Até ao fim de ${e.mes_nome} de ${e.ano}`, tone: 'neutral' }}
          note={<>{e.descricao} <SourceLink url={eego} /></>} />
        <Kpi label="Garantias de origem solar" scope={String(y1)} value={num(tech('Solar', y1))} unit="GO"
          delta={{ text: `${num(tech('Solar', y2))} GO em ${y2}`, tone: 'neutral' }}
          note={<>Estatística mensal da EEGO <SourceLink url={eego} /></>} />
        <Kpi label="Entidades registadas na EEGO" scope="2025 · segundo a ENSE" value={num(ent?.valor)} unit="entidades"
          delta={{ text: `${num(pub('GO_ENSE_2025_INSTALACOES_REGISTADAS')?.valor)} instalações de produção registadas`, tone: 'neutral' }}
          note={ent ? <>ENSE, fiscalização da EEGO de 2025 <SourceLink url={ent.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As garantias emitidas por tecnologia" ask="go-tecnologias" sub="Milhões de GO por ano, arredondados, pela data da emissão"
          legend={<Legend items={GO_YEARS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>A cogeração fóssil também recebe garantias de origem. Estatística mensal da EEGO <SourceLink url={eego} /></>}>
          <GroupedChart data={byTech} series={GO_YEARS} unit="milhões de GO" digits={2} />
        </ChartCard>

        <ChartCard title="Pela data da emissão e pelo mês de produção" ask="go-emissao-producao" sub="Milhões de GO por ano, arredondados: as mesmas garantias, contadas de duas maneiras"
          legend={<Legend items={WAYS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Pelo mês de produção, as GO da eletricidade produzida em cada mês; pela data da emissão, as emitidas em cada mês, seja qual for o mês de produção. Estatística mensal da EEGO <SourceLink url={eego} /></>}>
          <GroupedChart data={ways} series={WAYS} unit="milhões de GO" digits={2} />
        </ChartCard>

        <ChecksCard title="As tecnologias somam a emissão" checks={checks} sub="Em cada ano, as cinco tecnologias face ao total emitido" />
        <DiscrepancyCard title="As garantias emitidas em 2025, em duas fontes" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
