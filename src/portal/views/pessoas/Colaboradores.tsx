import { usePessoas } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const YEARS = [2023, 2024, 2025];
const GENDER = [{ key: 'Homens', label: 'Homens', color: C.hidrica }, { key: 'Mulheres', label: 'Mulheres', color: C.gas }];
const RATES = [{ key: 'Taxa de rotatividade', label: 'Rotatividade', color: '#1F2C5C' }, { key: 'Taxa de saídas voluntárias', label: 'Saídas voluntárias', color: C.gas },
  { key: 'Taxa de novas contratações', label: 'Novas contratações', color: C.prev }];
const AGE = [{ key: 'Idade média', label: 'Idade média', color: C.hidrica }, { key: 'Antiguidade média', label: 'Antiguidade média', color: C.anterior }];

export default function Colaboradores() {
  const s = usePessoas();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.colaboradores;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const rows = (keys: string[]) => YEARS.map(ano => ({ label: String(ano), ...Object.fromEntries(keys.map(k => [k, d.series.find(x => x.indicador === k && x.ano === ano)?.valor ?? null])) }));
  const total = pub('PES_TOTAL_2025'), chile = pub('PES_CHILE'), mulheres = pub('PES_MULHERES_PCT'), rot = pub('PES_ROTATIVIDADE_2025'), idade = pub('PES_IDADE_2025'), stem = pub('PES_STEM');
  const checks = d.verificacao.filter(c => c.pagina === 'Colaboradores');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'pessoas/colaboradores');
  const sources = d.fontes.filter(x => ['RI25', 'R9M26', 'N9M26'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>Os colaboradores do Grupo REN no fim de cada ano, de 2023 a 2025, e em setembro de 2026</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Colaboradores do Grupo REN" scope="Fim de 2025" value={num(total?.valor)}
          delta={{ text: `${num(factNum(f, 'colaboradores_no_fim_de_2024_n'))} no fim de 2024`, tone: 'neutral' }}
          note={pub('PES_TOTAL_9M26') ? <>{num(factNum(f, 'colaboradores_em_setembro_de_2026_n'))} em setembro de 2026, segundo o relatório de 9M26 <SourceLink url={pub('PES_TOTAL_9M26')?.url ?? ''} /></> : undefined} />
        <Kpi label="Colaboradores no Chile" scope="Fim de 2025" value={num(chile?.valor)}
          delta={{ text: `${num(factNum(f, 'colaboradores_em_portugal_no_fim_de_2025_n'))} em Portugal`, tone: 'neutral' }}
          note={chile ? <>Relatório Integrado 2025 <SourceLink url={chile.url} /></> : undefined} />
        <Kpi label="Mulheres na REN" scope="Fim de 2025" value={pct(mulheres?.valor, 1)}
          delta={{ text: `${num(factNum(f, 'mulheres_no_fim_de_2025_n'))} mulheres`, tone: 'neutral' }}
          note={mulheres ? <>Relatório Integrado 2025 <SourceLink url={mulheres.url} /></> : undefined} />
        <Kpi label="Taxa de rotatividade" scope="2025" value={pct(rot?.valor, 1)}
          delta={{ text: `${pct(factNum(f, 'taxa_de_rotatividade_2024_pct'), 1)} em 2024; saídas voluntárias de ${pct(factNum(f, 'taxa_de_saidas_voluntarias_2025_pct'), 1)}`, tone: 'neutral' }}
          note={rot ? <>{num(factNum(f, 'novos_colaboradores_em_2025_n'))} entradas e {num(factNum(f, 'saidas_de_colaboradores_em_2025_n'))} saídas em 2025 <SourceLink url={rot.url} /></> : undefined} />
        <Kpi label="Idade média" scope="2025" value={num(idade?.valor, 1)} unit="anos"
          delta={{ text: `Antiguidade média de ${num(factNum(f, 'antiguidade_media_2025_anos'), 1)} anos`, tone: 'neutral' }}
          note={idade ? <>{num(factNum(f, 'idade_media_2023_anos'), 1)} anos em 2023 <SourceLink url={idade.url} /></> : undefined} />
        <Kpi label="Colaboradores em áreas STEM" scope="2025 · ciência, tecnologia, engenharia e matemática" value={num(stem?.valor)}
          delta={{ text: `Cerca de ${pct(factNum(f, 'colaboradores_em_areas_stem_cerca_de_pct'), 1)} do quadro`, tone: 'neutral' }}
          note={stem ? <>{pct(factNum(f, 'colaboradores_com_formacao_superior_2025_pct'), 1)} dos colaboradores têm formação superior <SourceLink url={stem.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Os colaboradores no fim de cada ano" ask="colaboradores-anos" sub="Homens e mulheres, de 2023 a 2025"
          legend={<Legend items={GENDER.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Relatório Integrado 2025, caracterização dos recursos humanos <SourceLink url={total?.url ?? ''} /></>}>
          <GroupedChart data={rows(GENDER.map(x => x.key))} series={GENDER} unit="colaboradores" digits={0} />
        </ChartCard>

        <ChartCard title="A rotatividade e as contratações" ask="rotatividade" sub="% dos colaboradores no fim de cada ano, de 2023 a 2025"
          legend={<Legend items={RATES.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Relatório Integrado 2025, gestão do talento <SourceLink url={rot?.url ?? ''} /></>}>
          <GroupedChart data={rows(RATES.map(x => x.key))} series={RATES} unit="%" />
        </ChartCard>

        <ChartCard title="A idade e a antiguidade médias" sub="Anos, de 2023 a 2025"
          legend={<Legend items={AGE.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Relatório Integrado 2025 <SourceLink url={idade?.url ?? ''} /></>}>
          <GroupedChart data={rows(AGE.map(x => x.key))} series={AGE} unit="anos" />
        </ChartCard>

        <ChecksCard title="Os colaboradores somam o total" checks={checks}
          sub="Homens e mulheres, Portugal e Chile, as entradas e saídas face ao total e a rotatividade, recalculados" />
        <DiscrepancyCard title="Os colaboradores em setembro de 2026" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
