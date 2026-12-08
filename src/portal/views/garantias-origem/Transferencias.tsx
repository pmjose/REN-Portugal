import { useGarantiasOrigem } from '../../data/store';
import { num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';
import { goFlow, goYears, mgo } from './go';

const TRADE = [{ key: 'imp', label: 'Importadas', color: C.importacao }, { key: 'exp', label: 'Exportadas', color: C.eolica }];
const ACCOUNTS = [
  { key: 'dgeg', label: 'Para a DGEG', color: C.hidrica },
  { key: 'cur', label: 'Para o CUR', color: C.gas },
  { key: 'outros', label: 'Entre outras contas', color: C.anterior },
];

export default function Transferencias() {
  const s = useGarantiasOrigem();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.transferencias;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const e = d.edicao, GO_YEARS = goYears(e), y1 = e.ano - 1, y2 = e.ano - 2;
  const eego = d.fontes.find(x => x.id === 'EEGO_STAT')?.url ?? '', esp = pub('GO_ENSE_2025_IMPORTACAO_ESPANHA');
  const lei = pub('GO_ENSE_2025_LEILOES_NUMERO'), ri = pub('GO_RI25_LEILOES_NUMERO');
  const flow = (f: string, ano: number) => mgo(d.fluxos.find(x => x.fluxo === f && x.ano === ano)?.go);
  const trade = GO_YEARS.map(y => ({ label: y.label, imp: flow('Importação', y.ano), exp: flow('Exportação', y.ano) }));
  const accounts = GO_YEARS.map(y => ({
    label: y.label, dgeg: flow('Transferência para a DGEG', y.ano), cur: flow('Transferência para o CUR', y.ano), outros: flow('Transferência entre outras contas', y.ano),
  }));
  const checks = d.verificacao.filter(c => c.pagina === 'Transferências');
  const sources = d.fontes.filter(x => ['EEGO_STAT', 'ENSE_EEGO25', 'ENSE_EEGO24', 'RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>As trocas de garantias de origem com outros países europeus e as transferências no registo nacional, de {y2} a {e.mes === 12 ? e.ano : `${e.mes_nome} de ${e.ano}`}</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Garantias de origem exportadas" scope={String(y1)} value={num(goFlow(d, 'Exportação', y1))} unit="GO"
          delta={{ text: `${num(goFlow(d, 'Exportação', y2))} GO em ${y2}`, tone: 'neutral' }}
          note={<>Estatística mensal da EEGO <SourceLink url={eego} /></>} />
        <Kpi label="Garantias de origem importadas" scope={String(y1)} value={num(goFlow(d, 'Importação', y1))} unit="GO"
          delta={{ text: `Em 2025, ${num(esp?.valor, 1)} milhões de Espanha (${pct(pub('GO_ENSE_2025_IMPORTACAO_ESPANHA_PCT')?.valor, 1)}), segundo a ENSE`, tone: 'neutral' }}
          note={esp ? <>EEGO <SourceLink url={eego} /> · ENSE <SourceLink url={esp.url} /></> : undefined} />
        <Kpi label="Transferidas para a DGEG" scope={String(y1)} value={num(goFlow(d, 'Transferência para a DGEG', y1))} unit="GO"
          delta={{ text: `${num(goFlow(d, 'Transferência para a DGEG', y2))} GO em ${y2}`, tone: 'neutral' }}
          note={<>Estatística mensal da EEGO <SourceLink url={eego} /></>} />
        <Kpi label="Leilões de garantias da DGEG" scope="2025 · segundo a ENSE" value={num(lei?.valor)} unit="leilões"
          delta={{ text: `${num(pub('GO_ENSE_2025_LEILOES_VOLUME')?.valor, 2)} milhões de GO, ${num(pub('GO_ENSE_2025_LEILOES_RECEITA')?.valor, 1)} M€ de receita`, tone: 'neutral' }}
          note={lei ? <>ENSE, fiscalização da EEGO de 2025 <SourceLink url={lei.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As trocas com os outros registos europeus" ask="go-trocas" sub="Milhões de GO importadas e exportadas por ano, arredondados"
          legend={<Legend items={TRADE.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Segundo a ENSE, as importações de 2025 vieram de {num(pub('GO_ENSE_2025_IMPORTACAO_PAISES')?.valor)} países <SourceLink url={pub('GO_ENSE_2025_IMPORTACAO_PAISES')?.url ?? ''} />. Estatística mensal da EEGO <SourceLink url={eego} /></>}>
          <GroupedChart data={trade} series={TRADE} unit="milhões de GO" digits={2} />
        </ChartCard>

        <ChartCard title="As transferências no registo nacional" ask="go-transferencias" sub="Milhões de GO por ano, arredondados: para a DGEG, para o CUR e entre outras contas"
          legend={<Legend items={ACCOUNTS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>A DGEG vende em leilão as garantias da produção com regime remuneratório bonificado: desde julho de 2021, {num(ri?.valor)} leilões, {num(pub('GO_RI25_LEILOES_VOLUME')?.valor, 1)} milhões de GO e cerca de {num(pub('GO_RI25_LEILOES_RECEITA')?.valor)} M€ de receita líquida para os consumidores, segundo a REN <SourceLink url={ri?.url ?? ''} /></>}>
          <GroupedChart data={accounts} series={ACCOUNTS} unit="milhões de GO" digits={2} />
        </ChartCard>

        <ChecksCard title="A EEGO e a ENSE, lado a lado" checks={checks} sub="As exportações, as importações e as transferências da estatística da EEGO face ao relatório de fiscalização da ENSE" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
