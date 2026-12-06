import { useDistribuicao } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { OperatorsChart, YearsChart } from '../../charts/distribuicao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

export default function Rede() {
  const s = useDistribuicao();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.rede;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const kpi = (k: string, y: number) => d.indicadores.find(i => i.chave === k && i.ano === y)?.valor ?? null;
  const years = [2021, 2022, 2023, 2024, 2025];
  const net = years.map(y => ({ ano: y, valor: kpi('KM_REDE', y) ?? 0, linha: kpi('RAMAIS', y) }));
  const ruptures = years.map(y => ({ ano: y, valor: kpi('ROTURAS', y) ?? 0, linha: kpi('ROTURAS_POR_1000_KM', y) }));
  const km = pub('DIST_KM_2025'), built = pub('DIST_KM_SECUNDARIA_2025'), ramais = pub('DIST_RAMAIS_2025'), novos = pub('DIST_PONTOS_NOVOS'), inv = pub('DIST_PDIRD_INVESTIMENTO');
  const checks = d.verificacao.filter(c => c.pagina === 'Rede e ligações');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'distribuicao/rede');
  const sources = d.fontes.filter(x => ['RI25', 'PDIRD26', 'QSG25', 'PGWEB'].includes(x.id));
  const url = (k: string) => d.indicadores.find(i => i.chave === k)?.url ?? '';

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A rede da REN Portgás de 2021 a 2025 e o plano de investimento para 2027-2031</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Extensão da rede" scope="Fim de 2025 · com ramais" value={num(km?.valor)} unit="km"
          delta={{ text: `${num(factNum(f, 'rede_de_baixa_pressao_km'))} km em baixa pressão e ${num(factNum(f, 'rede_de_media_pressao_km'))} km em média pressão`, tone: 'neutral' }}
          note={km ? <>{num(factNum(f, 'extensao_da_rede_2024_km'))} km no fim de 2024 <SourceLink url={km.url} /></> : undefined} />
        <Kpi label="Rede construída em 2025" scope="Relatório Integrado" value={num(built?.valor, 1)} unit="km"
          delta={{ text: `De rede secundária, e ${num(factNum(f, 'ramais_construidos_2025_km'), 1)} km de ramais`, tone: 'neutral' }}
          note={built ? <>O PDIRD 2026 dá 114 643 m de nova extensão construída <SourceLink url={built.url} /></> : undefined} />
        <Kpi label="Ramais construídos" scope="2025" value={num(ramais?.valor)}
          delta={{ text: `${num(factNum(f, 'ramais_no_fim_de_2025_n'))} ramais no fim do ano`, tone: 'neutral' }}
          note={ramais ? <>1,7 pontos de abastecimento por ramal <SourceLink url={ramais.url} /></> : undefined} />
        <Kpi label="Novos pontos de abastecimento" scope="2025" value={num(novos?.valor)}
          delta={{ text: 'Casas novas, casas adaptadas, mercado novo e grandes consumidores', tone: 'neutral' }}
          note={novos ? <>Captados no ano <SourceLink url={novos.url} /></> : undefined} />
        <Kpi label="Peso na rede do país" scope="km no fim de 2025 · ERSE · cálculo nosso" value={pct(factNum(f, 'peso_na_rede_de_distribuicao_do_pais_pct_calculado'))}
          delta={{ text: `${num(factNum(f, 'posicao_entre_os_operadores_por_km_n'))}.º dos onze operadores em km de rede`, tone: 'neutral' }}
          note={`${num(factNum(f, 'pontos_de_regulacao_e_medida_n'))} pontos de regulação e medida, ${num(factNum(f, 'ligacoes_a_rede_de_transporte_n'))} ligações à rede de transporte`} />
        <Kpi label="Investimento no PDIRD 2026" scope="Previsto para 2027 a 2031" value={num(inv?.valor, 1)} unit="M€"
          delta={{ text: `Mais ${num(factNum(f, 'acrescimo_face_ao_pdird_2024_pct'))}% do que o PDIRD 2024`, tone: 'neutral' }}
          note={inv ? <>Proposta da REN Portgás de 30 de abril de 2026 <SourceLink url={inv.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="A rede e os ramais, 2021 a 2025" ask="rede-anos" sub="km de rede no fim de cada ano (barras) e ramais de abastecimento (linha)"
          legend={<Legend items={[{ label: 'km de rede', color: C.gas }, { label: 'Ramais', ink: true }]} />}
          foot={<>Relatório Integrado 2025, indicadores técnicos <SourceLink url={url('KM_REDE')} /></>}>
          <YearsChart data={net} unit="km" barName="Extensão da rede" lineName="Ramais" lineUnit="ramais" />
        </ChartCard>

        <ChartCard title="Roturas na rede, 2021 a 2025" ask="roturas" sub="Roturas no ano (barras) e por 1 000 km de rede (linha)"
          legend={<Legend items={[{ label: 'Roturas', color: C.alerta }, { label: 'Por 1 000 km', ink: true }]} />}
          foot={<>As obras de terceiros junto da rede são, segundo a REN, a principal ameaça à sua integridade. Relatório Integrado 2025 <SourceLink url={url('ROTURAS')} /></>}>
          <YearsChart data={ruptures} unit="roturas" barName="Roturas" lineName="Roturas por 1 000 km" lineUnit="" color={C.alerta} />
        </ChartCard>

        <ChartCard wide title="As redes de distribuição do país" sub="km de rede no fim de 2025, segundo a ERSE"
          foot={<>Relatório da qualidade de serviço técnica do setor do gás 2025 (Quadro 2-2) <SourceLink url={pub('DIST_ERSE_TOTAL_KM')?.url ?? ''} /></>}>
          <OperatorsChart data={d.operadores.map(o => ({ ord: o.ord, valor: o.km, anterior: o.km_2024 }))} unit="km" />
        </ChartCard>

        <ChecksCard title="A rede coincide com a ERSE" checks={checks}
          sub="A extensão do Relatório Integrado comparada com a da ERSE e com a soma das redes de baixa e de média pressão" />
        <DiscrepancyCard title="A extensão e a construção da rede, nos relatórios" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
