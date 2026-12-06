import { useInvestimento } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { PlanPeriodsChart, ProjectsChart } from '../../charts/investimento';
import { DRIVER_COLOUR } from '../../charts/investimento-series';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, MilestonesList, ReadingCard, SourceLink } from '../area-kit';

export default function Pdirt() {
  const s = useInvestimento();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.pdirt;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const total = pub('PDIRT_TOTAL'), q1 = pub('PDIRT_A_REALIZAR_Q1'), ant = pub('PDIRT_ANTERIORES'), erse = pub('PDIRT_ERSE_EQUILIBRADA'), sines = pub('SINES_ZGP'), vigor = pub('DGEG_PDIRT_VIGOR');
  const periods = [
    { label: '2025-2029', base: pub('PDIRT_BASE_Q1')?.valor ?? 0, complementares: pub('PDIRT_COMPL_Q1')?.valor ?? 0 },
    { label: '2030-2034', base: pub('PDIRT_BASE_Q2')?.valor ?? 0, complementares: pub('PDIRT_COMPL_Q2')?.valor ?? 0 },
  ];
  const projects = d.pdirt_complementares.map(p => ({ projeto: p.projeto, indutor: p.indutor, min: p.min, max: p.max }));
  const steps = d.marcos.filter(m => m.plano === 'PDIRT');
  const checks = d.verificacao.filter(c => c.pagina === 'PDIRT · eletricidade');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'investimento/pdirt');
  const sources = d.fontes.filter(x => ['PDIRT', 'PDIRTA', 'CP128E', 'CP128P', 'COM24', 'MG26', 'DGEG', 'RI25'].includes(x.id));
  const drivers = [
    { label: 'Energia renovável', color: DRIVER_COLOUR['Desenvolvimento do aproveitamento do potencial de energia renovável'] },
    { label: 'Ligação a polos de consumo', color: DRIVER_COLOUR['Ligação a polos de consumo'] },
    { label: 'Sustentabilidade', color: DRIVER_COLOUR.Sustentabilidade },
  ];

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A proposta de PDIRT 2025-2034 da REN, o parecer da ERSE e o estado da aprovação</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Investimento proposto para 2025-2034" scope="PDIRT · a custos totais" value={num(total?.valor, 1)} unit="M€"
          delta={{ text: `${num(factNum(f, 'projetos_base_2025_2034_milhoes_eur'), 1)} M€ em projetos base e ${num(factNum(f, 'projetos_complementares_2025_2034_milhoes_eur'), 1)} M€ em complementares`, tone: 'neutral' }}
          note={total ? <>{num(pub('PDIRT_PRIMARIOS')?.valor, 1)} M€ a custos primários, segundo a ERSE <SourceLink url={total.url} /></> : undefined} />
        <Kpi label="Estado da proposta de PDIRT" scope="Segundo a DGEG, em dezembro de 2026" value="por aprovar"
          delta={{ text: 'Versão final enviada à DGEG em setembro de 2025', tone: 'neutral' }}
          note={vigor ? <>Em aplicação está o PDIRT-E 2021, para 2022-2031, segundo a DGEG <SourceLink url={vigor.url} /></> : undefined} />
        <Kpi label="Investimento a realizar na rede em 2025-2029" scope="ERSE · com os planos anteriores" value={num(q1?.valor)} unit="M€"
          delta={{ text: `A proposta pesa ${pct(factNum(f, 'peso_da_proposta_de_2025_2029_no_investimento_total_a_realizar_em_2025_2029_pct'), 0)} deste total`, tone: 'neutral' }}
          note={q1 ? <>Três vezes o executado no quinquénio anterior, segundo a ERSE <SourceLink url={q1.url} /></> : undefined} />
        <Kpi label="Por realizar dos planos de 2019 e de 2021" scope="ERSE · parecer de junho de 2025" value={num(ant?.valor)} unit="M€"
          delta={{ text: 'Projetos já aprovados, ainda por executar', tone: 'neutral' }}
          note={ant ? <>PDIRT-E 2019 e PDIRT-E 2021 <SourceLink url={ant.url} /></> : undefined} />
        <Kpi label="Parecer da ERSE" scope="Junho de 2025" value="equilibrada"
          delta={{ text: 'No seu cenário, os projetos complementares dois anos mais tarde', tone: 'neutral' }}
          note={erse ? <>Decisão de investimento condicionada pedida para {num(pub('PDIRT_DFI_COND')?.valor)} M€ <SourceLink url={erse.url} /></> : undefined} />
        <Kpi label="Aprovado fora do plano" scope="Agosto de 2024 · Zona de Grande Procura de Sines" value={num(sines?.valor)} unit="M€"
          delta={{ text: `Até ${num(pub('SINES_ZGP_GVA')?.valor, 1)} GVA de nova capacidade de ligação em Sines`, tone: 'neutral' }}
          note={sines ? <>E cerca de {num(pub('OUTROS_REFORCOS_2024')?.valor)} M€ noutros reforços da rede <SourceLink url={sines.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Projetos base e complementares por quinquénio" ask="pdirt-quinquenios" sub="M€ a custos totais na proposta de PDIRT 2025-2034"
          legend={<Legend items={[{ label: 'Projetos Base', color: C.hidrica }, { label: 'Projetos Complementares', color: C.eolica }]} />}
          foot={<>Os complementares de 2025-2029 são «cerca de 208 milhões de euros». ERSE, documento de enquadramento da consulta pública n.º 128 <SourceLink url={pub('PDIRT_BASE_Q1')?.url ?? ''} /></>}>
          <PlanPeriodsChart data={periods} />
        </ChartCard>

        <ChartCard title="As etapas do PDIRT" sub="Da aprovação do plano em aplicação à proposta para 2025-2034">
          <MilestonesList items={steps} />
        </ChartCard>

        <ChartCard wide title="Os projetos complementares da proposta" ask="pdirt-complementares" sub="M€ a custos diretos externos, segundo a ficha de cada projeto; a Zona Livre Tecnológica de Viana do Castelo é um intervalo"
          legend={<Legend items={drivers} />}
          foot={<>A custos totais, a Zona Livre Tecnológica vai de 88 a 160 M€. Proposta de PDIRT 2025-2034, Anexo 8 <SourceLink url={d.pdirt_complementares[0]?.url ?? ''} /></>}>
          <ProjectsChart data={projects} />
        </ChartCard>

        <ChecksCard title="Os valores da proposta somam o total" checks={checks}
          sub="Os blocos, os quinquénios e as fichas dos projetos complementares comparados com os totais da ERSE" />
        <DiscrepancyCard title="O PDIRT, nos documentos" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
