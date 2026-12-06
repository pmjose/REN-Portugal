import { useDistribuicao } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { RankingChart, ReadingsChart } from '../../charts/distribuicao';
import { C, finite } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

export default function Contadores() {
  const s = useDistribuicao();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.contadores;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const rd = (k: string, q: number | null, y = 2025) => d.leituras.find(x => x.indicador === k && x.ano === y && x.trimestre === q)?.n ?? 0;
  const quarters = [1, 2, 3, 4].map(q => ({ t: `${q}.º trimestre`, ord: rd('LEITURAS_ORD', q), clientes: rd('LEITURAS_CLIENTES', q), ate64: rd('LEITURAS_64_DIAS', q) }));
  const freq = pub('DIST_LEITURAS_PCT'), padrao = pub('DIST_LEITURAS_PADRAO'), padrao96 = pub('DIST_LEITURAS_PADRAO_96'), regra = pub('DIST_LEITURAS_REGRA');
  const cont = pub('DIST_CONTADORES'), vida = pub('DIST_VIDA_12'), smart = pub('DIST_CONTADORES_INTELIGENTES');
  const ranking = d.ranking.filter(r => r.indicador === 'LEITURAS_64_DIAS');
  const clients = rd('LEITURAS_CLIENTES', null), clients24 = rd('LEITURAS_CLIENTES', null, 2024);
  const checks = d.verificacao.filter(c => c.pagina === 'Contadores e leituras');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'distribuicao/contadores');
  const sources = d.fontes.filter(x => ['QSC25', 'PQS25', 'RI25', 'PDIRD26'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>Leituras e contadores da REN Portgás em 2025, no relatório da qualidade de serviço e na ERSE</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Frequência de leitura" scope="2025 · ERSE" value={pct(freq?.valor, 1)}
          delta={{ text: `Padrão aplicável: ${num(padrao?.valor)}% · ${num(factNum(f, 'posicao_entre_os_operadores_n'))}.º de ${num(factNum(f, 'operadores_n'))} operadores`, tone: 'neutral' }}
          note={regra ? <>Leituras feitas até {num(regra.valor)} dias depois da anterior, para clientes até 10 000 m3 por ano <SourceLink url={regra.url} /></> : undefined} />
        <Kpi label="Leituras feitas pela REN Portgás" scope="2025" value={num(rd('LEITURAS_ORD', null))}
          delta={{ text: `${num(rd('LEITURAS_ORD', null, 2024))} em 2024`, tone: 'neutral' }}
          note={pub('DIST_LEITURAS_ORD') ? <>Relatório da qualidade de serviço, Quadro 13 <SourceLink url={pub('DIST_LEITURAS_ORD')?.url ?? ''} /></> : undefined} />
        <Kpi label="Leituras comunicadas por clientes" scope="2025 · clientes ou comercializadores" value={num(clients)}
          delta={{ text: `${num(clients24)} em 2024`, tone: 'neutral' }}
          note="Somam-se às leituras da REN Portgás no cálculo da frequência de leitura" />
        <Kpi label="Contadores instalados" scope="2025 · Relatório Integrado" value={`cerca de ${num(cont?.valor)}`}
          delta={{ text: `Dos quais cerca de ${num(pub('DIST_CONTADORES_RENOV')?.valor)} por renovação ao fim de 20 anos`, tone: 'neutral' }}
          note={cont ? <>Com novos pontos de abastecimento e renovações legais <SourceLink url={cont.url} /></> : undefined} />
        <Kpi label="Ciclo de vida dos contadores" scope="PDIRD 2026" value={num(vida?.valor)} unit="anos"
          delta={{ text: 'Era de 20 anos até à Portaria n.º 321/2019', tone: 'neutral' }}
          note={vida ? <>O Relatório Integrado ainda fala de renovação ao fim de 20 anos <SourceLink url={vida.url} /></> : undefined} />
        <Kpi label="Contadores inteligentes" scope="2025" value="não publicado"
          delta={{ text: 'A REN fala de uma campanha de instalação, sem dizer quantos', tone: 'neutral' }}
          note={smart ? <>Relatório Integrado 2025 <SourceLink url={smart.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="A frequência de leitura dos onze operadores" ask="leituras-ranking" sub="% de leituras até 64 dias depois da anterior em 2025, segundo a ERSE"
          foot={<>O padrão é de {num(padrao?.valor)}% para os operadores com menos de 15% dos contadores dentro das instalações dos clientes, como a REN Portgás, e de {num(padrao96?.valor)}% para os outros, como a Lisboagás, a única abaixo do seu. ERSE, qualidade de serviço comercial 2025 <SourceLink url={padrao96?.url ?? ranking[0]?.url ?? ''} /></>}>
          <RankingChart data={ranking.map(r => ({ ord: r.ord, pct: r.pct, cumpre: r.cumpre }))} standards={finite([padrao96?.valor, padrao?.valor])} label="Leituras até 64 dias" />
        </ChartCard>

        <ChartCard title="As leituras de cada trimestre" ask="leituras-trimestres" sub="2025 · feitas pela REN Portgás e comunicadas por clientes ou comercializadores"
          legend={<Legend items={[{ label: 'REN Portgás', color: C.gas }, { label: 'Clientes ou comercializadores', color: C.media }, { label: 'Até 64 dias após a anterior', ink: true }]} />}
          foot={<>Relatório anual de qualidade de serviço 2025 da REN Portgás, Quadro 13 <SourceLink url={pub('DIST_LEITURAS_ORD')?.url ?? ''} /></>}>
          <ReadingsChart data={quarters} />
        </ChartCard>

        <ChecksCard title="As leituras coincidem com a ERSE" checks={checks}
          sub="As leituras do relatório da REN Portgás, recalculadas, comparadas com a percentagem da ERSE" />
        <DiscrepancyCard title="Leituras e contadores, nos relatórios" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
