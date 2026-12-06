import { useGasesRenovaveis } from '../../data/store';
import { factNum, factStr, num, pct } from '../../data/fmt';
import { BarsChart } from '../../charts/distribuicao';
import { C } from '../../charts/scale';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, CoworkButton, DiscrepancyCard, MilestonesList, ReadingCard, SourceLink } from '../area-kit';

export default function Hidrogenio() {
  const s = useGasesRenovaveis();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const g = s.data;
  const page = g.paginas.hidrogenio;
  const f = page.factos;
  const pub = (id: string) => g.factos_publicados.find(x => x.id === id);
  const rntg = pub('H2_LIMITE_RNTG'), rndg = pub('H2_LIMITE_RNDG'), dur = pub('H2_BRAGA_DURACAO'), com = pub('H2_BRAGA_COMISSIONAMENTO'), sem = pub('H2_SEM_INJECAO_2025');
  const limits = [
    { label: 'Rede de transporte (RNTG)', valor: rntg?.valor ?? 0, color: C.gas, nota: 'Despacho n.º 3264/2025' },
    { label: 'Gás entregue pela RNTG às redes de distribuição', valor: pub('H2_ENTREGA_RNTG')?.valor ?? 0, color: C.media, nota: 'Despacho n.º 2791/2025' },
    { label: 'Redes de distribuição (RNDG), em volume', valor: rndg?.valor ?? 0, color: C.carrico, nota: 'Despacho n.º 2791/2025' },
    { label: 'Mistura final a injetar na RNDG', valor: pub('H2_TRANSITORIO_RNDG')?.valor ?? 0, color: C.ap, nota: 'Despacho n.º 2791/2025' },
  ];
  const requests = [
    { label: 'Hidrogénio, à rede de transporte (2025)', valor: pub('PEDIDOS_RNTG_H2')?.valor ?? 0, color: C.gas, nota: 'Pedidos de pronúncia da DGEG' },
    { label: 'Biometano, à rede de transporte (2025)', valor: pub('PEDIDOS_RNTG_BIO')?.valor ?? 0, color: C.carrico, nota: 'Pedidos de pronúncia da DGEG' },
    { label: 'Hidrogénio, à REN Portgás (até março de 2026)', valor: pub('PEDIDOS_PORTGAS_H2')?.valor ?? 0, color: C.gas, nota: 'Pedidos de informação' },
    { label: 'Biometano, à REN Portgás (até março de 2026)', valor: pub('PEDIDOS_PORTGAS_BIO')?.valor ?? 0, color: C.carrico, nota: 'Pedidos de informação' },
  ];
  const discrepancies = g.discrepancias.filter(x => x.pagina === 'gases-renovaveis/hidrogenio');
  const sources = g.fontes.filter(x => ['D3264', 'D2791', 'D806', 'H2BRAGA', 'RI25', 'PDIRG', 'PDIRD26', 'PQS25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={g.meta} published>O hidrogénio nas redes de gás da REN: os limites legais de 2025, o projeto-piloto H2 Braga e os pedidos de ligação</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Limite na rede de transporte" scope="Despacho n.º 3264/2025" value={pct(rntg?.valor, 0)}
          delta={{ text: `O regulamento de 2022, revogado, fixava ${num(factNum(f, 'quota_do_regulamento_de_2022_revogado_pct'))}% até 2025`, tone: 'neutral' }}
          note={rntg ? <>Limite técnico de concentração de hidrogénio <SourceLink url={rntg.url} /></> : undefined} />
        <Kpi label="Limite nas redes de distribuição" scope="Despacho n.º 2791/2025" value={pct(rndg?.valor, 0)} unit="em volume"
          delta={{ text: `Até ${num(factNum(f, 'limite_na_mistura_a_injetar_na_distribuicao_pct'))}% na mistura final a injetar`, tone: 'neutral' }}
          note={rndg ? <>O biometano não tem limite de concentração nestas redes <SourceLink url={rndg.url} /></> : undefined} />
        <Kpi label="Redes certificadas" scope="Relatório Integrado 2025" value={`${num(factNum(f, 'certificacao_transporte_e_carrico_pct'))}% e ${num(factNum(f, 'certificacao_distribuicao_ren_portgas_pct'))}%`}
          delta={{ text: 'Transporte e Carriço; distribuição da REN Portgás', tone: 'neutral' }}
          note={pub('H2_CERT_RNTG') ? <>A plena adaptação da RNTG e do Carriço a 10% está estimada em cerca de {num(factNum(f, 'custo_de_adaptar_a_10_pct_milhoes_eur'))} M€ (PDIRG) <SourceLink url={pub('H2_CERT_RNTG')?.url ?? ''} /></> : undefined} />
        <Kpi label="Projeto-piloto H2 Braga" scope={`Aprovado pela ERSE a ${factStr(f, 'h2_braga_aprovacao_texto')}`} value={num(dur?.valor)} unit="meses"
          delta={{ text: `Misturas até ${num(factNum(f, 'h2_braga_mistura_maxima_pct'))}% para cerca de ${num(factNum(f, 'h2_braga_clientes_n'))} clientes do distrito de Braga`, tone: 'neutral' }}
          note={com ? <>Comissionamento previsto para o {factStr(f, 'h2_braga_comissionamento_previsto_texto')}; nenhuma publicação encontrada confirma o início da injeção <SourceLink url={com.url} /></> : undefined} />
        <Kpi label="Gás renovável injetado" scope="Rede da REN Portgás, até 2025" value="nenhum"
          delta={{ text: 'Segundo o relatório da qualidade de serviço de 2025', tone: 'neutral' }}
          note={sem ? <>«ainda não ocorreu qualquer injeção de gás de origem renovável» <SourceLink url={sem.url} /></> : undefined} />
        <Kpi label="Primeiro leilão de gases renováveis" scope="PDIRG 2026-2035" value={num(factNum(f, 'projetos_de_hidrogenio_do_primeiro_leilao_n'))} unit="projetos de hidrogénio"
          delta={{ text: `${num(factNum(f, 'hidrogenio_do_leilao_na_rede_de_transporte_gwh_ano'), 3)} GWh/ano na RNTG e ${num(factNum(f, 'hidrogenio_do_leilao_nas_redes_de_distribuicao_gwh_ano'), 3)} nas redes de distribuição`, tone: 'neutral' }}
          note={pub('LEILAO_PROJETOS_H2') ? <>Metade para injeção na RNTG, e um projeto de biometano <SourceLink url={pub('LEILAO_PROJETOS_H2')?.url ?? ''} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Os limites de hidrogénio de 2025" ask="limites-h2" sub="% máxima de hidrogénio no gás, segundo os regulamentos das redes"
          foot="Limites técnicos de concentração, não metas. A Estratégia Nacional para o Hidrogénio, de 2020, fixa metas à parte.">
          <BarsChart data={limits} unit="% de hidrogénio" />
        </ChartCard>

        <ChartCard title="Pedidos de projetos de gases renováveis" ask="pedidos" sub="Pedidos de pronúncia à rede de transporte em 2025 e de informação à REN Portgás até março de 2026"
          foot="Pedidos, não ligações feitas: até ao fim de 2025 não houve injeção de gás de origem renovável na rede da REN Portgás.">
          <BarsChart data={requests} unit="pedidos" />
        </ChartCard>

        <ChartCard wide title="Os marcos do hidrogénio nas redes" sub="Datas dos regulamentos, da aprovação do H2 Braga e do comissionamento previsto">
          <MilestonesList items={g.marcos.filter(m => m.tema === 'hidrogenio')} />
        </ChartCard>

        <DiscrepancyCard title="O hidrogénio nos documentos" items={discrepancies} />
      </div>
      <AreaProvenance meta={g.meta} sources={sources} />
    </div>
  );
}
