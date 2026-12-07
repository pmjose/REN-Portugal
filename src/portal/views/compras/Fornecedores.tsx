import { useCompras } from '../../data/store';
import { num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { BarsChart } from '../../charts/distribuicao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const SUPPLIERS = [{ key: 'qualificados', label: 'Fornecedores qualificados', color: C.hidrica }, { key: 'qualificacoes', label: 'Qualificações', color: C.prev }];
const LEVEL_COLOUR = [C.eolica, C.hidrica, '#1F2C5C'];

export default function Fornecedores() {
  const s = useCompras();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.fornecedores;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const q = pub('COM_QUALIFICADOS_2025'), ql = pub('COM_QUALIFICACOES_2025'), sbti = pub('COM_SBTI_2025'), ac = pub('COM_ACADEMIA');
  const levels = d.niveis.map((n, i) => ({ label: `Nível ${n.nivel}`, valor: n.pct, color: LEVEL_COLOUR[i] ?? C.hidrica, nota: n.perfil }));
  const years = d.anos.map(a => ({ label: String(a.ano), qualificados: a.qualificados, qualificacoes: a.qualificacoes }));
  const checks = d.verificacao.filter(c => c.pagina === 'Fornecedores');
  const sources = d.fontes.filter(x => ['RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>Os fornecedores do Grupo REN: a qualificação, os níveis, as metas climáticas e a Academia de Sustentabilidade</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Fornecedores qualificados" scope="2025" value={num(q?.valor)}
          delta={{ text: `${num(pub('COM_QUALIFICADOS_2024')?.valor)} em 2024 e ${num(pub('COM_QUALIFICADOS_2023')?.valor)} em 2023`, tone: 'neutral' }}
          note={q ? <>Relatório Integrado 2025 <SourceLink url={q.url} /></> : undefined} />
        <Kpi label="Qualificações de fornecedores" scope="2025" value={num(ql?.valor)}
          delta={{ text: `Mais ${pct(pub('COM_QUALIFICACOES_VAR')?.valor, 0)} do que em 2024`, tone: 'neutral' }}
          note={ql ? <>Relatório Integrado 2025 <SourceLink url={ql.url} /></> : undefined} />
        <Kpi label="Volume a fornecedores com metas SBTi" scope="2025 · volume contratado" value={pct(sbti?.valor, 0)}
          delta={{ text: `Meta de ${pct(pub('COM_SBTI_META')?.valor, 0)} até 2030`, tone: 'neutral' }}
          note={sbti ? <>Metas definidas ou alinhadas com a Science Based Targets initiative <SourceLink url={sbti.url} /></> : undefined} />
        <Kpi label="Academia de Sustentabilidade" scope="Participantes desde 2024" value={num(ac?.valor)}
          delta={{ text: 'Chegou ao Chile em 2025, para os fornecedores da Transemel', tone: 'neutral' }}
          note={ac ? <>Formação de fornecedores em temas ESG <SourceLink url={ac.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Os fornecedores qualificados por nível" ask="fornecedores-niveis" sub="% dos fornecedores qualificados, do nível 1 (menor valor) ao 3"
          foot={<>A REN classifica os fornecedores por tipo, dimensão e localização. Relatório Integrado 2025 <SourceLink url={d.niveis[0]?.url ?? ''} /></>}>
          <BarsChart data={levels} unit="%" />
        </ChartCard>

        <ChartCard title="A qualificação de fornecedores, 2023 a 2025" ask="fornecedores-anos" sub="Fornecedores qualificados e qualificações feitas em cada ano"
          legend={<Legend items={SUPPLIERS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Relatório Integrado 2025, evolução do volume de compras e do número de qualificações <SourceLink url={d.anos[0]?.url ?? ''} /></>}>
          <GroupedChart data={years} series={SUPPLIERS} unit="n.º" digits={0} />
        </ChartCard>

        <ChecksCard title="Os níveis e as variações dos fornecedores" checks={checks} sub="Os três níveis somam 100%, e as variações publicadas recalculadas" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
