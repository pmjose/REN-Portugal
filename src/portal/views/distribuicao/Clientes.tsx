import { useState } from 'react';
import { useDistribuicao, usePortgasMap } from '../../data/store';
import { factNum, factStr, num, pct } from '../../data/fmt';
import { ConcelhoMap, OperatorsChart, YearsChart } from '../../charts/distribuicao';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

type Metric = 'pontos' | 'mwh' | 'densidade';
const METRICS: { id: Metric; label: string; unit: string }[] = [
  { id: 'pontos', label: 'Pontos de abastecimento', unit: 'pontos' },
  { id: 'mwh', label: 'Energia veiculada', unit: 'MWh' },
  { id: 'densidade', label: 'Pontos por km² (cálculo nosso)', unit: 'por km²' },
];

export default function Clientes() {
  const s = useDistribuicao();
  const m = usePortgasMap();
  const [metric, setMetric] = useState<Metric>('pontos');
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.clientes;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const c25 = d.concelhos.filter(c => c.ano === 2025);
  const area = (nome: string) => (m.status === 'ready' ? m.data.concelhos.find(c => c.nome === nome)?.area_ha ?? null : null);
  const values = c25.map(c => {
    const ha = area(c.concelho);
    const valor = metric === 'pontos' ? c.pontos : metric === 'mwh' ? c.mwh : ha ? Math.round((100 * c.pontos) / ha) : 0;
    return { concelho: c.concelho, distrito: c.distrito, valor };
  });
  const unit = METRICS.find(x => x.id === metric)?.unit ?? '';
  const years = [2021, 2022, 2023, 2024, 2025].map(y => ({
    ano: y,
    valor: d.indicadores.find(i => i.chave === 'PONTOS_ABASTECIMENTO' && i.ano === y)?.valor ?? 0,
    linha: d.indicadores.find(i => i.chave === 'GAS_VEICULADO' && i.ano === y)?.valor ?? null,
  }));
  const segs = [
    { nome: 'Baixa pressão até 10 000 m3/ano', pontos: pub('DIST_BPI_PONTOS'), gwh: pub('DIST_BPI_GWH') },
    { nome: 'Baixa pressão acima de 10 000 m3/ano', pontos: pub('DIST_BPS_PONTOS'), gwh: pub('DIST_BPS_GWH') },
    { nome: 'Média pressão', pontos: pub('DIST_MP_PONTOS'), gwh: pub('DIST_MP_GWH') },
  ];
  const totPontos = segs.reduce((x, r) => x + (r.pontos?.valor ?? 0), 0), totGwh = segs.reduce((x, r) => x + (r.gwh?.valor ?? 0), 0);
  const sorted = [...c25].sort((a, b) => b.pontos - a.pontos);
  const pts = pub('DIST_PONTOS_2025'), gwh = pub('DIST_GWH_2025'), pen = pub('DIST_PENETRACAO');
  const checks = d.verificacao.filter(c => c.pagina === 'Clientes e consumo');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'distribuicao/clientes');
  const sources = d.fontes.filter(x => ['RI25', 'PDIRD26', 'PGWEB', 'QSG25', 'CAOP25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A rede de distribuição da REN Portgás em 2025, por concelho, no Relatório Integrado, no PDIRD 2026 e na ERSE</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Pontos de abastecimento" scope="Fim de 2025" value={num(pts?.valor)}
          delta={{ text: `Mais ${num(factNum(f, 'aumento_liquido_de_pontos_face_ao_fim_de_2024_n'))} do que no fim de 2024`, tone: 'neutral' }}
          note={pts ? <>Em {num(factNum(f, 'concelhos_n'))} concelhos dos distritos do Porto, de Braga e de Viana do Castelo <SourceLink url={pts.url} /></> : undefined} />
        <Kpi label="Energia veiculada" scope="2025 · Relatório Integrado" value={num(gwh?.valor)} unit="GWh"
          delta={{ text: `Menos ${num(factNum(f, 'descida_da_energia_veiculada_2025_relatorio_integrado_pct'), 1)}% do que em 2024`, tone: 'neutral' }}
          note={gwh ? <>O PDIRD 2026 dá {num(factNum(f, 'energia_veiculada_2025_pdird_gwh'))} GWh <SourceLink url={gwh.url} /></> : undefined} />
        <Kpi label="Taxa de penetração" scope="2025 · Relatório Integrado" value={pct(pen?.valor, 0)}
          delta={{ text: 'Com cerca de 411 mil pontos de abastecimento ativos', tone: 'neutral' }}
          note={pen ? <>Taxa de penetração ativa, como a REN a publica <SourceLink url={pen.url} /></> : undefined} />
        <Kpi label="Concelho com mais clientes" scope="Fim de 2025 · PDIRD 2026" value={factStr(f, 'concelho_com_mais_pontos') || '—'} unit={`${num(factNum(f, 'concelho_com_mais_pontos_n'))} pontos`}
          delta={{ text: `Mais energia: ${factStr(f, 'concelho_com_mais_energia')}, ${num(factNum(f, 'concelho_com_mais_energia_mwh'))} MWh`, tone: 'neutral' }} />
        <Kpi label="Peso no país" scope="Pontos de entrega · ERSE · cálculo nosso" value={pct(factNum(f, 'peso_nos_pontos_de_entrega_do_pais_pct_calculado'))}
          delta={{ text: `${num(factNum(f, 'posicao_entre_os_operadores_por_pontos_n'))}.º de ${num(factNum(f, 'operadores_de_distribuicao_n'))} operadores, depois da ${factStr(f, 'operador_com_mais_pontos')}`, tone: 'neutral' }} />
        <Kpi label="Média pressão" scope="2025 · Relatório Integrado" value={num(factNum(f, 'media_pressao_gwh'))} unit="GWh"
          delta={{ text: `${num(factNum(f, 'media_pressao_pontos_n'))} pontos de abastecimento, ${pct((100 * (factNum(f, 'media_pressao_gwh') ?? 0)) / (gwh?.valor ?? 1), 0)} da energia (cálculo nosso)`, tone: 'neutral' }}
          note="A baixa pressão até 10 000 m3/ano junta 99,6% dos pontos de abastecimento" />
      </div>

      <div className="v-grid">
        <ChartCard wide title="Os 29 concelhos da REN Portgás" ask="mapa-concelhos" sub="Fim de 2025 · passe o cursor ou o foco por um concelho"
          foot={<>Valores do PDIRD 2026 (Anexo 1). Limites dos concelhos: Carta Administrativa Oficial de Portugal 2025, Direção-Geral do Território <SourceLink url="https://ogcapi.dgterritorio.gov.pt/collections/municipios" /></>}>
          <div className="v-map-toggles" role="group" aria-label="Valor do mapa">
            {METRICS.map(x => <button key={x.id} type="button" aria-pressed={metric === x.id} onClick={() => setMetric(x.id)}>{x.label}</button>)}
          </div>
          {m.status === 'ready' ? <ConcelhoMap map={m.data} values={values} unit={unit} label={METRICS.find(x => x.id === metric)?.label ?? ''} /> : <ViewLoading state={m} />}
        </ChartCard>

        <ChartCard title="Pontos de abastecimento e gás veiculado, 2021 a 2025" sub="Pontos no fim de cada ano (barras) e TWh veiculados (linha)"
          foot={<>Relatório Integrado 2025, indicadores técnicos <SourceLink url={d.indicadores.find(i => i.chave === 'GAS_VEICULADO')?.url ?? ''} /></>}>
          <YearsChart data={years} unit="pontos" barName="Pontos de abastecimento" lineName="Gás veiculado" lineUnit="TWh" />
        </ChartCard>

        <ChartCard title="Os operadores de distribuição do país" ask="operadores" sub="Pontos de entrega no fim de 2025, segundo a ERSE"
          foot={<>Relatório da qualidade de serviço técnica do setor do gás 2025 (Quadro 2-1) <SourceLink url={pub('DIST_ERSE_TOTAL_PONTOS')?.url ?? ''} /></>}>
          <OperatorsChart data={d.operadores.map(o => ({ ord: o.ord, valor: o.pontos, anterior: o.pontos_2024 }))} unit="pontos" />
        </ChartCard>

        <ChartCard title="Os três segmentos de clientes" sub="Pontos de abastecimento e energia veiculada em 2025"
          foot={<>Relatório Integrado 2025 <SourceLink url={pub('DIST_MP_GWH')?.url ?? ''} /></>}>
          <div className="v-table-wrap">
            <table className="v-table v-segments">
              <thead><tr><th>Segmento</th><th className="is-num">Pontos</th><th className="is-num">GWh</th></tr></thead>
              <tbody>
                {segs.map(r => <tr key={r.nome}><td>{r.nome}</td><td className="is-num">{num(r.pontos?.valor)}</td><td className="is-num">{num(r.gwh?.valor)}</td></tr>)}
                <tr><td><b>Total</b></td><td className="is-num"><b>{num(totPontos)}</b></td><td className="is-num"><b>{num(totGwh)}</b></td></tr>
              </tbody>
            </table>
          </div>
        </ChartCard>

        <ChartCard wide title="Os concelhos, um a um" sub="Fim de 2025 · PDIRD 2026, Anexo 1, e os valores que a REN Portgás publica em portgas.pt"
          foot="A energia de portgas.pt é a do Anexo 3 do PDIRD e os km de portgas.pt incluem os ramais; os pontos de abastecimento coincidem nos dois.">
          <div className="v-table-wrap">
            <table className="v-table v-concelhos">
              <thead><tr><th>Concelho</th><th>Distrito</th><th className="is-num">Pontos</th><th className="is-num">MWh (PDIRD)</th><th className="is-num">MWh (portgas.pt)</th><th className="is-num">km de rede (portgas.pt)</th></tr></thead>
              <tbody>
                {sorted.map(c => (
                  <tr key={c.concelho}><td>{c.concelho}</td><td>{c.distrito}</td><td className="is-num">{num(c.pontos)}</td><td className="is-num">{num(c.mwh)}</td>
                    <td className="is-num">{num(c.web_mwh)}</td><td className="is-num">{num(c.web_km)}</td></tr>
                ))}
              </tbody>
            </table>
          </div>
        </ChartCard>

        <ChecksCard title="Os concelhos somam os totais publicados" checks={checks}
          sub="Os 29 concelhos do PDIRD e os três segmentos comparados com o Relatório Integrado e com a ERSE" />
        <DiscrepancyCard title="A energia veiculada em 2025, nos relatórios" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
