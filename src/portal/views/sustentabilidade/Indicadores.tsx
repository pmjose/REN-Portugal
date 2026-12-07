import { useSustentabilidade } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const PERIODS = [{ key: '2024', label: '2024', color: C.anterior }, { key: '2025', label: '2025', color: C.hidrica }, { key: '9M2026', label: 'Janeiro a setembro de 2026', color: C.prev }];

export default function Indicadores() {
  const s = useSustentabilidade();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.indicadores;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const csa = pub('SUS_CSA_2025'), msci = pub('SUS_MSCI'), cdp = pub('SUS_CDP'), capex = pub('SUS_TAX_CAPEX_2025'), vn = pub('SUS_TAX_VN_2025'), sbti = pub('SUS_SBTI_2025');
  const kpis = ['Volume de negócios', 'CAPEX', 'OPEX'];
  const taxonomy = kpis.map(k => ({ label: k, ...Object.fromEntries(d.taxonomia.filter(t => t.kpi === k).map(t => [t.periodo, t.alinhado_pct])) }));
  const checks = d.verificacao.filter(c => c.pagina === 'Indicadores ESG');
  const sources = d.fontes.filter(x => ['RI25', 'R9M26'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>As notações ESG de 2025, o alinhamento com a Taxonomia europeia e os compromissos de sustentabilidade do Grupo REN</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Corporate Sustainability Assessment" scope="S&P Global · 2025" value={num(csa?.valor)} unit="pontos"
          delta={{ text: `Mais ${num(factNum(f, 'subida_da_pontuacao_da_sp_face_a_2024_pontos'))} pontos do que em 2024`, tone: 'neutral' }}
          note={csa ? <>Relatório Integrado 2025 <SourceLink url={csa.url} /></> : undefined} />
        <Kpi label="Notação ESG da MSCI" scope="2025" value="AAA"
          delta={{ text: 'A pontuação máxima, segundo a REN', tone: 'neutral' }}
          note={msci ? <>E o estatuto Prime no ISS <SourceLink url={msci.url} /></> : undefined} />
        <Kpi label="CDP Climate Change" scope="2025" value="A"
          delta={{ text: 'CDP Supplier Engagement: A', tone: 'neutral' }}
          note={cdp ? <>Relatório Integrado 2025 <SourceLink url={cdp.url} /></> : undefined} />
        <Kpi label="CAPEX alinhado com a Taxonomia" scope="2025 · Taxonomia europeia" value={pct(capex?.valor, 1)}
          delta={{ text: `${pct(factNum(f, 'capex_alinhado_com_a_taxonomia_2024_pct'), 1)} em 2024; ${pct(factNum(f, 'capex_alinhado_com_a_taxonomia_de_janeiro_a_setembro_de_2026_pct'), 1)} de janeiro a setembro de 2026`, tone: 'neutral' }}
          note={capex ? <>Relatório Integrado 2025 e relatório de resultados 9M26 <SourceLink url={capex.url} /></> : undefined} />
        <Kpi label="Volume de negócios alinhado" scope="2025 · Taxonomia europeia" value={pct(vn?.valor, 1)}
          delta={{ text: `${pct(factNum(f, 'volume_de_negocios_alinhado_com_a_taxonomia_de_janeiro_a_setembro_de_2026_pct'), 1)} de janeiro a setembro de 2026`, tone: 'neutral' }}
          note={vn ? <>Relatório Integrado 2025 e relatório de resultados 9M26 <SourceLink url={vn.url} /></> : undefined} />
        <Kpi label="Compras a fornecedores alinhados com o SBTi" scope="2025 · volume contratado" value={pct(sbti?.valor, 0)}
          delta={{ text: 'Compromisso de 50% até 2030', tone: 'neutral' }}
          note={sbti ? <>Science Based Targets initiative <SourceLink url={sbti.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As notações ESG de 2025" ask="esg-notacoes" sub="Como o Relatório Integrado 2025 as publica">
          <ul className="v-rules">
            {d.notacoes.map(n => (
              <li key={n.entidade}><b>{n.entidade}.</b> {n.notacao}{n.nota ? `: ${n.nota.charAt(0).toLowerCase()}${n.nota.slice(1)}` : ''} <SourceLink url={n.url} /></li>
            ))}
          </ul>
        </ChartCard>

        <ChartCard title="O alinhamento com a Taxonomia europeia" ask="taxonomia" sub="% do volume de negócios, do CAPEX e do OPEX alinhada com atividades sustentáveis"
          legend={<Legend items={PERIODS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>2024 e 2025 do Relatório Integrado 2025; janeiro a setembro do relatório de resultados 9M26 <SourceLink url={d.taxonomia.find(t => t.periodo === '2025')?.url ?? ''} /></>}>
          <GroupedChart data={taxonomy} series={PERIODS} unit="%" />
        </ChartCard>

        <ChartCard title="Os compromissos de sustentabilidade" wide sub="O valor de 2025 e o desempenho face ao objetivo, como a REN os publica">
          <ul className="v-rules">
            {d.compromissos.map(c => (
              <li key={c.compromisso}><b>{c.compromisso}{c.ano_meta ? ` até ${c.ano_meta}` : ''}.</b> Em 2025: {c.em_2025}; desempenho: {c.desempenho}</li>
            ))}
          </ul>
        </ChartCard>

        <ChecksCard title="A Taxonomia, em euros e em percentagem" checks={checks}
          sub="A parte alinhada do volume de negócios, do CAPEX e do OPEX recalculada dos valores em euros" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
