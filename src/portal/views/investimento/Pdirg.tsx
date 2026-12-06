import { useInvestimento } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { ProposalChart } from '../../charts/investimento';
import { BarsChart } from '../../charts/distribuicao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, MilestonesList, ReadingCard, SourceLink } from '../area-kit';

export default function Pdirg() {
  const s = useInvestimento();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.pdirg;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const v = (id: string) => pub(id)?.valor ?? 0;
  const total = pub('PDIRG_TOTAL'), q1 = pub('PDIRG_Q1_PROPOSTO'), last = pub('PDIRG_ULTIMO_APROVADO'), vigor = pub('DGEG_PDIRG_VIGOR'), bio = pub('PDIRG_BIO_GASODUTO'), base = pub('PDIRG_BASE'), dfi = pub('PDIRG_DFI');
  const blocks = [
    { label: 'Projetos Base', valor: v('PDIRG_BASE'), color: C.gas },
    { label: 'Adaptação a misturas de hidrogénio até 10%', valor: v('PDIRG_H2'), color: C.carrico },
    { label: 'Duas novas cavidades no Carriço', valor: v('PDIRG_CAVIDADES'), color: C.media },
    { label: 'Receção de biometano na rede de transporte', valor: Math.round(10 * (v('PDIRG_BIO_GASODUTO') + v('PDIRG_BIO_PILOTO'))) / 10, color: C.prev,
      nota: `Gasoduto Monforte-Évora (${num(v('PDIRG_BIO_GASODUTO'), 1)} M€) e estação piloto de Monforte (${num(v('PDIRG_BIO_PILOTO'), 1)} M€)` },
  ];
  const proposal = [
    { label: 'Proposta da REN Gasodutos', rntg: v('PDIRG_Q1_RNTG'), tgnl: v('PDIRG_Q1_TGNL'), as: v('PDIRG_Q1_AS'), transversal: v('PDIRG_Q1_TRANSV') },
    { label: 'Cenário da ERSE', erse: v('PDIRG_Q1_ERSE') },
  ];
  const steps = d.marcos.filter(m => m.plano === 'PDIRG');
  const checks = d.verificacao.filter(c => c.pagina === 'PDIRG · gás');
  const sources = d.fontes.filter(x => ['PDIRG', 'CP132E', 'CP132P', 'DGEG'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A proposta de PDIRG 2026-2035 da REN Gasodutos, o parecer da ERSE e o estado da aprovação</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Investimento proposto para 2026-2035" scope="PDIRG · a custos totais" value={num(total?.valor, 1)} unit="M€"
          delta={{ text: `${num(base?.valor, 1)} M€ em projetos base, ${num(factNum(f, 'projetos_base_2026_2030_milhoes_eur'))} M€ deles em 2026-2030`, tone: 'neutral' }}
          note={total ? <>Rede de transporte, terminal de GNL e armazenamento subterrâneo <SourceLink url={total.url} /></> : undefined} />
        <Kpi label="Estado da proposta de PDIRG" scope="Segundo a DGEG, em dezembro de 2026" value="por aprovar"
          delta={{ text: 'Proposta de março de 2025, parecer da ERSE de outubro de 2025', tone: 'neutral' }}
          note={vigor ? <>Em aplicação está o PDIRGN 2017, para 2018-2027, segundo a DGEG <SourceLink url={vigor.url} /></> : undefined} />
        <Kpi label="Proposto para aprovação em 2026-2030" scope="REN Gasodutos" value={num(q1?.valor, 1)} unit="M€"
          delta={{ text: `A ERSE propõe ${num(factNum(f, 'cenario_da_erse_2026_2030_milhoes_eur'), 1)} M€, menos ${pct(factNum(f, 'reducao_do_investimento_a_aprovar_no_cenario_da_erse_pct'), 0)}`, tone: 'neutral' }}
          note={q1 ? <>Mais {num(factNum(f, 'ja_aprovado_a_parte_para_a_injecao_de_hidrogenio_milhoes_eur'), 1)} M€ já aprovados à parte para a injeção de hidrogénio <SourceLink url={q1.url} /></> : undefined} />
        <Kpi label="Último plano de gás aprovado" scope="PDIR-GN 2017 · investimentos de 2018 a 2022" value={num(last?.valor, 1)} unit="M€"
          delta={{ text: 'Para as três infraestruturas, no primeiro quinquénio do plano, segundo a ERSE', tone: 'neutral' }}
          note={last ? <>A ERSE considera que os ativos do sistema de gás estão a envelhecer <SourceLink url={last.url} /></> : undefined} />
        <Kpi label="Biometano na rede de transporte" scope="Projeto complementar · Alentejo" value={num(bio?.valor, 1)} unit="M€"
          delta={{ text: `Gasoduto Monforte-Évora, e ${num(factNum(f, 'estacao_piloto_de_monforte_milhoes_eur'), 1)} M€ numa estação piloto em Monforte`, tone: 'neutral' }}
          note={bio ? <>Para os pedidos de ligação de produtores de biometano no Alentejo <SourceLink url={bio.url} /></> : undefined} />
        <Kpi label="Decisão final de investimento pedida" scope="Projetos base de 2026-2030" value={num(dfi?.valor)} unit="M€"
          delta={{ text: `Dos ${num(factNum(f, 'projetos_base_2026_2030_milhoes_eur'))} M€ de projetos base a concretizar até 2030`, tone: 'neutral' }}
          note={dfi ? <>A REN Gasodutos pede ao concedente que a emita ao aprovar a proposta, segundo a ERSE <SourceLink url={dfi.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Os quatro blocos da proposta" ask="pdirg-blocos" sub="M€ a custos totais, de 2026 a 2035"
          foot={<>Os blocos somam o total da proposta. ERSE, documento de enquadramento da consulta pública n.º 132 <SourceLink url={total?.url ?? ''} /></>}>
          <BarsChart data={blocks} unit="M€" digits={1} />
        </ChartCard>

        <ChartCard title="2026-2030: a proposta e o cenário da ERSE" ask="pdirg-erse" sub="M€ propostos para aprovação, por infraestrutura, e o cenário de investimento da ERSE"
          legend={<Legend items={[{ label: 'Rede de transporte', color: C.gas }, { label: 'Terminal de GNL', color: C.gnl }, { label: 'Armazenamento', color: C.carrico }, { label: 'Transversal', color: C.media }, { label: 'Cenário da ERSE', ink: true }]} />}
          foot={<>O cenário da ERSE é uma recomendação. ERSE, parecer à proposta de PDIRG 2025 <SourceLink url={pub('PDIRG_Q1_ERSE')?.url ?? ''} /></>}>
          <ProposalChart data={proposal} />
        </ChartCard>

        <ChartCard title="As etapas do PDIRG" sub="Da aprovação do plano em aplicação à proposta para 2026-2035">
          <MilestonesList items={steps} />
        </ChartCard>

        <ChecksCard title="Os blocos somam o total" checks={checks}
          sub="Os quatro blocos e as parcelas de 2026-2030 comparados com os totais da proposta" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
