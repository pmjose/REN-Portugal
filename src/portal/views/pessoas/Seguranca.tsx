import { usePessoas } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { SAFETY } from '../../charts/empresa-series';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const GROUPS = Object.entries(SAFETY).map(([key, color]) => ({ key, label: key, color }));

export default function Seguranca() {
  const s = usePessoas();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.seguranca;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const index = (field: 'indice_frequencia' | 'indice_gravidade') => [2023, 2024, 2025].map(ano => ({ label: String(ano),
    ...Object.fromEntries(d.seguranca.filter(x => x.ano === ano).map(x => [x.grupo, x[field]])) }));
  const mortais = pub('PES_SEG_MORTAIS'), freq = pub('PES_IF_GLOBAL_2025'), grav = pub('PES_IG_GLOBAL_2025'), eps = pub('PES_SEG_ACIDENTES_EPS'), abs = pub('PES_ABSENTISMO_2025'), f9 = pub('PES_IF_GLOBAL_9M26');
  const checks = d.verificacao.filter(c => c.pagina === 'Segurança no trabalho');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'pessoas/seguranca');
  const sources = d.fontes.filter(x => ['RI25', 'R9M26'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>Os acidentes de trabalho e os índices de frequência e de gravidade dos colaboradores da REN e dos prestadores de serviços, de 2023 a 2025</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Acidentes mortais" scope="2025 · colaboradores e prestadores de serviços" value={num(mortais?.valor)}
          delta={{ text: 'Nenhum acidente mortal em 2025', tone: 'neutral' }}
          note={mortais ? <>Relatório Integrado 2025, acidentes de trabalho <SourceLink url={mortais.url} /></> : undefined} />
        <Kpi label="Índice de frequência global" scope="2025 · por milhão de horas trabalhadas" value={num(freq?.valor, 1)}
          delta={{ text: `${num(factNum(f, 'indice_de_frequencia_global_2024_por_milhao_de_horas'), 1)} em 2024 e ${num(factNum(f, 'indice_de_frequencia_global_2023_por_milhao_de_horas'), 1)} em 2023`, tone: 'neutral' }}
          note={freq ? <>Colaboradores da REN e prestadores de serviços; 2024 corrigido pela REN <SourceLink url={freq.url} /></> : undefined} />
        <Kpi label="Índice de gravidade global" scope="2025 · dias perdidos por milhão de horas" value={num(grav?.valor, 1)}
          delta={{ text: `${num(factNum(f, 'indice_de_gravidade_global_2024_por_milhao_de_horas'), 1)} em 2024`, tone: 'neutral' }}
          note={grav ? <>Mais {pct(factNum(f, 'aumento_do_indice_de_gravidade_dos_prestadores_de_servicos_em_2025_pct'), 0)} nos prestadores de serviços, segundo a REN <SourceLink url={grav.url} /></> : undefined} />
        <Kpi label="Acidentes de prestadores de serviços" scope="2025 · com baixa" value={num(eps?.valor)}
          delta={{ text: `${num(factNum(f, 'dias_perdidos_pelos_prestadores_de_servicos_em_2025_n'))} dias perdidos`, tone: 'neutral' }}
          note={eps ? <>Colaboradores da REN: {num(factNum(f, 'acidentes_com_baixa_de_colaboradores_da_ren_em_2025_n'))} acidentes e {num(factNum(f, 'dias_perdidos_pelos_colaboradores_da_ren_em_2025_n'))} dias perdidos <SourceLink url={eps.url} /></> : undefined} />
        <Kpi label="Taxa de absentismo" scope="2025 · colaboradores da REN" value={pct(abs?.valor, 1)}
          delta={{ text: `${pct(factNum(f, 'taxa_de_absentismo_por_doenca_2025_pct'), 1)} por doença`, tone: 'neutral' }}
          note={abs ? <>Relatório Integrado 2025 <SourceLink url={abs.url} /></> : undefined} />
        <Kpi label="Índice de frequência de janeiro a setembro" scope="2026 · global, por milhão de horas" value={num(f9?.valor, 1)}
          delta={{ text: `${num(factNum(f, 'indice_de_frequencia_global_de_janeiro_a_setembro_de_2025_por_milhao_de_horas'), 1)} no mesmo período de 2025`, tone: 'neutral' }}
          note={f9 ? <>Com colaboradores diretos e indiretos. Relatório de resultados 9M26 <SourceLink url={f9.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="O índice de frequência, 2023 a 2025" ask="seguranca-indices" sub="Acidentes por milhão de horas trabalhadas, como a REN os publica"
          legend={<Legend items={GROUPS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Os valores de 2024 foram corrigidos pela REN. Relatório Integrado 2025 <SourceLink url={d.seguranca[0]?.url ?? ''} /></>}>
          <GroupedChart data={index('indice_frequencia')} series={GROUPS} unit="por milhão de horas" />
        </ChartCard>

        <ChartCard title="O índice de gravidade, 2023 a 2025" sub="Dias perdidos por milhão de horas trabalhadas"
          legend={<Legend items={GROUPS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Relatório Integrado 2025, gráficos dos índices <SourceLink url={d.seguranca[0]?.url ?? ''} /></>}>
          <GroupedChart data={index('indice_gravidade')} series={GROUPS} unit="por milhão de horas" />
        </ChartCard>

        <ChartCard title="Os acidentes de trabalho de 2025" ask="seguranca-acidentes" sub="O quadro do relatório, por grupo e por género">
          <ul className="v-rules">
            {d.acidentes.map(a => (
              <li key={a.grupo}><b>{a.grupo}.</b> {num(a.homens)} homens e {num(a.mulheres)} mulheres; {num(a.horas_homens)} e {num(a.horas_mulheres)} horas trabalhadas;
                {' '}{num(a.nao_mortais)} acidentes com baixa, {num(a.dias_perdidos)} dias perdidos e nenhum acidente mortal <SourceLink url={a.url} /></li>
            ))}
          </ul>
        </ChartCard>

        <ChecksCard title="Os índices face ao quadro de 2025" checks={checks}
          sub="O índice de gravidade recalculado dos dias perdidos e das horas, e as variações publicadas recalculadas" />
        <DiscrepancyCard title="O índice de frequência, no gráfico e no quadro" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
