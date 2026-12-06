import { useGasesRenovaveis } from '../../data/store';
import { factNum, factStr, num, pct } from '../../data/fmt';
import { BarsChart, ProjectionChart } from '../../charts/distribuicao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

export default function Biometano() {
  const s = useGasesRenovaveis();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const g = s.data;
  const page = g.paginas.biometano;
  const f = page.factos;
  const pub = (id: string) => g.factos_publicados.find(x => x.id === id);
  const peso = pub('BIO_PESO_2025'), first = pub('BIOGNL_PRIMEIRA'), ped = pub('PEDIDOS_PORTGAS_BIO'), pot = pub('BIO_PORTGAS_POTENCIAL'), p30 = pub('PAB_2030_TWH');
  const plan = [
    { label: 'Potencial em 2030', valor: pub('PAB_2030_TWH')?.valor ?? 0, color: C.carrico, nota: `Até ${num(pub('PAB_2030_PCT')?.valor, 1)}% do consumo de gás natural previsto para 2030` },
    { label: 'Potencial em 2040, só por digestão anaeróbia', valor: pub('PAB_2040_DIGESTAO_TWH')?.valor ?? 0, color: C.media, nota: 'Plano de Ação para o Biometano' },
    { label: 'Potencial em 2040, com novas tecnologias', valor: pub('PAB_2040_TWH')?.valor ?? 0, color: C.gas, nota: `Até ${num(pub('PAB_2040_PCT')?.valor, 1)}% do consumo previsto na rede pública para 2030` },
  ];
  const discrepancies = g.discrepancias.filter(x => x.pagina === 'gases-renovaveis/biometano');
  const sources = g.fontes.filter(x => ['PDIRD26', 'RCM41', 'RI25', 'D2791', 'RQS26'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={g.meta} published>O biometano no sistema de gás: o que entrou em 2025, o que o PDIRD 2026 projeta por concelho e o plano nacional</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Peso nas entradas no sistema" scope="2025 · Relatório Integrado" value={pct(peso?.valor, 2)}
          delta={{ text: 'Produção renovável nacional, como BioGNL', tone: 'neutral' }}
          note={peso ? <>Entregue numa unidade autónoma de gás, não injetado nas redes da REN <SourceLink url={peso.url} /></> : undefined} />
        <Kpi label="Primeira descarga de BioGNL" scope="Numa UAG do Sistema Nacional de Gás" value={factStr(f, 'primeira_descarga_de_biognl_texto') || '—'}
          delta={{ text: 'Biometano liquefeito, entregue por cisterna', tone: 'neutral' }}
          note={first ? <>Relatório Integrado 2025 <SourceLink url={first.url} /></> : undefined} />
        <Kpi label="Pedidos de biometano à REN Portgás" scope="Até março de 2026 · PDIRD 2026" value={num(ped?.valor)}
          delta={{ text: `E ${num(factNum(f, 'pedidos_de_pronuncia_de_biometano_a_rede_de_transporte_2025_n'))} pedidos de pronúncia à rede de transporte em 2025`, tone: 'neutral' }}
          note={ped ? <>Pedidos de informação sobre injeção, não ligações <SourceLink url={ped.url} /></> : undefined} />
        <Kpi label="Maior injeção projetada" scope="PDIRD 2026 · cenário dos projetos em tramitação" value={factStr(f, 'concelho_com_maior_injecao_projetada') || '—'} unit={`${num(factNum(f, 'maior_injecao_projetada_mwh'))} MWh/ano`}
          delta={{ text: `${factStr(f, 'concelho_com_maior_substituicao')} produziria ${num(factNum(f, 'maior_substituicao_pct'))}% do seu consumo`, tone: 'neutral' }}
          note={`Projeções em ${num(factNum(f, 'concelhos_com_injecao_projetada_n'))} concelhos; ${factStr(f, 'concelho_sem_projeto_em_tramitacao')} ainda não tem projeto em tramitação na DGEG`} />
        <Kpi label="Potencial na área da REN Portgás" scope="Relatório Integrado 2025" value={`${num(pot?.valor)} a ${num(factNum(f, 'potencial_na_area_da_ren_portgas_maximo_pct'))}%`} unit="do volume veiculado"
          delta={{ text: `${num(factNum(f, 'primeiras_unidades_a_ligar_a_ren_portgas_em_2026_n'))} primeiras unidades a ligar em 2026, segundo a REN`, tone: 'neutral' }}
          note={pot ? <>Estudo da REN Portgás <SourceLink url={pot.url} /></> : undefined} />
        <Kpi label="Potencial nacional em 2030" scope="Plano de Ação para o Biometano" value={num(p30?.valor, 1)} unit="TWh"
          delta={{ text: `Até ${num(factNum(f, 'substituicao_em_2030_pct'), 1)}% do consumo de gás natural previsto`, tone: 'neutral' }}
          note={p30 ? <>Potencial estimado; o plano prevê vir a definir metas vinculativas <SourceLink url={p30.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="A injeção projetada em cada concelho" ask="biometano-concelhos" sub="MWh por ano de gases renováveis face ao consumo do concelho · PDIRD 2026, Anexo 3"
          legend={<Legend items={[{ label: 'Injeção projetada', color: C.carrico }, { label: 'Consumo do concelho', color: C.media }]} />}
          foot={<>Projeção, não gás injetado. Penafiel e Vila do Conde aparecem com o mesmo valor; Gondomar ainda não tem projeto em tramitação na DGEG; em Viana do Castelo o projeto é de hidrogénio. PDIRD 2026 <SourceLink url={g.renovavel_concelhos[0]?.url ?? ''} /></>}>
          <ProjectionChart data={g.renovavel_concelhos} />
        </ChartCard>

        <ChartCard title="O Plano de Ação para o Biometano" ask="plano-biometano" sub="TWh por ano de biometano que o plano estima possíveis"
          foot={<>Potenciais, não metas: «definir metas de produção nacionais vinculativas» é uma das medidas do plano <SourceLink url={pub('PAB_SEM_METAS')?.url ?? ''} /></>}>
          <BarsChart data={plan} unit="TWh" digits={1} />
        </ChartCard>

        <ChartCard title="As regras para injetar biometano" sub="Regulamento da Qualidade de Serviço e regulamento das redes de distribuição"
          foot={<>Primeira descarga de BioGNL: {factStr(f, 'primeira_descarga_de_biognl_texto')}, numa UAG do Sistema Nacional de Gás <SourceLink url={first?.url ?? ''} /></>}>
          <ul className="v-rules">
            <li><b>Metano</b> no mínimo {num(pub('QUAL_BIO_CH4')?.valor)}% mol, com o mesmo índice de Wobbe e a mesma densidade do gás natural <SourceLink url={pub('QUAL_BIO_CH4')?.url ?? ''} /></li>
            <li><b>Sem limite de concentração</b> nas redes de distribuição, ao contrário do hidrogénio <SourceLink url={pub('BIO_SEM_LIMITE')?.url ?? ''} /></li>
            <li><b>Potencial, não metas:</b> o plano nacional prevê vir a definir metas vinculativas de produção e injeção <SourceLink url={pub('PAB_SEM_METAS')?.url ?? ''} /></li>
          </ul>
        </ChartCard>

        <DiscrepancyCard title="A injeção projetada, no PDIRD" items={discrepancies} />
      </div>
      <AreaProvenance meta={g.meta} sources={sources} />
    </div>
  );
}
