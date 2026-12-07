import { usePessoas } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const YEARS = [{ key: '2024', label: '2024', color: C.anterior }, { key: '2025', label: '2025', color: C.hidrica }];

export default function Formacao() {
  const s = usePessoas();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.formacao;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const serie = (ind: string) => [2023, 2024, 2025].map(ano => ({ label: String(ano), v: d.series.find(x => x.indicador === ind && x.ano === ano)?.valor ?? null }));
  const areaNames = [...new Set(d.formacao_areas.map(a => a.area))];
  const byArea = areaNames.map(a => ({ label: a, ...Object.fromEntries(d.formacao_areas.filter(x => x.area === a && x.ano >= 2024).map(x => [String(x.ano), x.horas])) }));
  const horas = pub('PES_HORAS_2025'), media = pub('PES_MEDIA_HORAS_2025'), inv = pub('PES_INVESTIMENTO_COLAB'), efic = pub('PES_EFICACIA'), trainees = pub('PES_TRAINEES'), esg = pub('PES_FORMACAO_ESG');
  const checks = d.verificacao.filter(c => c.pagina === 'Formação e talento');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'pessoas/formacao');
  const sources = d.fontes.filter(x => ['RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A formação dos colaboradores do Grupo REN de 2023 a 2025: horas, média por colaborador, áreas e o programa de trainees</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Horas de formação" scope="2025 · todos os colaboradores" value={num(horas?.valor)} unit="h"
          delta={{ text: `${num(factNum(f, 'horas_de_formacao_2024_horas'))} horas em 2024`, tone: 'neutral' }}
          note={horas ? <>{pct(factNum(f, 'colaboradores_com_formacao_2025_pct'), 0)} dos colaboradores tiveram formação <SourceLink url={horas.url} /></> : undefined} />
        <Kpi label="Horas por colaborador" scope="2025 · média" value={num(media?.valor)} unit="h"
          delta={{ text: `${num(factNum(f, 'media_de_horas_de_formacao_por_colaborador_2024_horas'))} horas em 2024`, tone: 'neutral' }}
          note={media ? <>{num(factNum(f, 'participacoes_em_formacao_2025_n'))} participações em formação em 2025 <SourceLink url={media.url} /></> : undefined} />
        <Kpi label="Investimento por colaborador" scope="2025 · formação e desenvolvimento" value={num(inv?.valor)} unit="€"
          delta={{ text: `${num(factNum(f, 'investimento_em_formacao_em_2025_milhoes_eur'), 2)} M€ em 2025, no compromisso de ${num(factNum(f, 'compromisso_de_investimento_em_formacao_de_2024_a_2027_milhoes_eur'))} M€ de 2024 a 2027`, tone: 'neutral' }}
          note={inv ? <>Desempenho de {pct(factNum(f, 'desempenho_face_ao_compromisso_de_formacao_pct'), 0)} face ao objetivo, segundo a REN <SourceLink url={inv.url} /></> : undefined} />
        <Kpi label="Eficácia da formação" scope="2025 · índice de monitorização" value={pct(efic?.valor, 0)}
          delta={{ text: `Satisfação com a formação de ${pct(factNum(f, 'satisfacao_com_a_formacao_2025_pct'), 0)}`, tone: 'neutral' }}
          note={efic ? <>Avaliadas pelos colaboradores e pelas chefias <SourceLink url={efic.url} /></> : undefined} />
        <Kpi label="Trainees" scope="2025 · estágio profissional de 12 meses" value={num(trainees?.valor)}
          delta={{ text: `${pct(factNum(f, 'trainees_integrados_na_empresa_pct'), 0)} integrados na empresa`, tone: 'neutral' }}
          note={trainees ? <>{num(factNum(f, 'participacoes_em_eventos_e_feiras_de_emprego_2025_n'))} participações em eventos e feiras de emprego <SourceLink url={trainees.url} /></> : undefined} />
        <Kpi label="Colaboradores com formação ESG" scope="Compromisso de 100% até 2030" value={pct(esg?.valor, 1)}
          delta={{ text: `Desempenho de ${pct(esg?.valor, 1)} face ao objetivo, segundo a REN`, tone: 'neutral' }}
          note={esg ? <>Relatório Integrado 2025, compromissos <SourceLink url={esg.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As horas de formação, 2023 a 2025" ask="formacao-horas" sub="Horas de formação de todos os colaboradores, o total por género"
          foot={<>Relatório Integrado 2025, indicadores de formação <SourceLink url={horas?.url ?? ''} /></>}>
          <GroupedChart data={serie('Horas de formação')} series={[{ key: 'v', label: 'Horas de formação', color: C.hidrica }]} unit="h" digits={0} height={240} />
        </ChartCard>

        <ChartCard title="As horas por área de formação" ask="formacao-areas" sub="Horas em 2024 e em 2025"
          legend={<Legend items={YEARS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Em 2025 as quatro áreas somam mais horas do que o total por género. Relatório Integrado 2025 <SourceLink url={d.formacao_areas[0]?.url ?? ''} /></>}>
          <GroupedChart data={byArea} series={YEARS} unit="h" digits={0} />
        </ChartCard>

        <ChartCard title="A média de horas por colaborador" sub="Horas de formação por colaborador, de 2023 a 2025"
          foot={<>Relatório Integrado 2025 <SourceLink url={media?.url ?? ''} /></>}>
          <GroupedChart data={serie('Média de horas de formação')} series={[{ key: 'v', label: 'Média de horas', color: C.prev }]} unit="h" digits={0} height={240} />
        </ChartCard>

        <ChecksCard title="As horas somam o total" checks={checks}
          sub="As horas por género face ao total, a média por colaborador e as áreas de 2023 e 2024, recalculadas" />
        <DiscrepancyCard title="As horas de formação de 2025, no relatório" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
