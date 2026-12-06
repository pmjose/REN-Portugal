import { useAtivos } from '../../data/store';
import { factNum, factStr, num, pct } from '../../data/fmt';
import { ChangesChart, QuartersChart, type ChangeRow, type QuarterRow } from '../../charts/ativos';
import { BarsChart } from '../../charts/distribuicao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

// Quadro B's indicators as the chart names them; for the protection systems a higher value is better.
const SHORT: Record<number, { label: string; melhor: 'baixo' | 'alto' }> = {
  1: { label: 'Falhas em linhas', melhor: 'baixo' },
  2: { label: 'Defeitos com origem em linhas', melhor: 'baixo' },
  3: { label: 'Falhas em subestações', melhor: 'baixo' },
  4: { label: 'Falhas em transformadores', melhor: 'baixo' },
  5: { label: 'Falhas maiores em disjuntores', melhor: 'baixo' },
  7: { label: 'Segurança das funções de proteção', melhor: 'alto' },
};

export default function Falhas() {
  const s = useAtivos();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.falhas;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const changes: ChangeRow[] = d.fiabilidade.filter(r => r.variacao != null && SHORT[r.ord])
    .map(r => ({ label: SHORT[r.ord].label, variacao: r.variacao!, v2025: r.v2025, v2024: r.v2024, unidade: r.unidade, melhor: SHORT[r.ord].melhor }));
  const quarters: QuarterRow[] = d.trimestres.map(q => ({ label: `${q.t}.º trimestre`, circuitos: q.horas_circuitos, transformadores: q.horas_transformadores,
    tdcl: q.tdcl, tdtp: q.tdtp, nc: q.circuitos, nt: q.transformadores }));
  const where = [
    { label: 'Caixas de corte geral ou postos de redução e medida de cliente', valor: factNum(f, 'fugas_em_caixas_de_corte_ou_postos_de_cliente_2025_n') ?? 0, color: C.gas },
    { label: 'Rede secundária', valor: pub('ATV_PG_FUGAS_SEC')?.valor ?? 0, color: C.alerta },
    { label: 'Rede primária', valor: (factNum(f, 'fugas_na_propria_rede_2025_n') ?? 0) - (pub('ATV_PG_FUGAS_SEC')?.valor ?? 0), color: C.carrico, nota: 'Três, segundo o Relatório Integrado' },
  ];
  const trf = d.fiabilidade.find(r => r.ord === 4), sub = d.fiabilidade.find(r => r.ord === 3);
  const fugas = pub('ATV_PG_FUGAS'), isol = pub('ATV_PG_ISOL_RACIO'), isoladores = pub('ATV_ISOLADORES'), ldar = pub('ATV_LDAR'), rntg = pub('ATV_RNTG_INTEGRIDADE'), julho = pub('ATV_PG_JULHO');
  const q2 = d.trimestres.find(q => q.tdcl === factNum(f, 'tdcl_mais_baixo_de_2025_pct'));
  const checks = d.verificacao.filter(c => c.pagina === 'Falhas e manutenção');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'ativos/falhas');
  const sources = d.fontes.filter(x => ['QS25', 'CAR25', 'EQ25', 'RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>As falhas dos equipamentos da RNT em 2025, a indisponibilidade de cada trimestre e a manutenção que a REN publica</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Falhas por transformador" scope="2025 · com indisponibilidade imediata" value={num(trf?.v2025, 4)}
          delta={{ text: `${num(trf?.v2024, 4)} em 2024: mais ${pct(trf?.variacao)}`, tone: 'neutral' }}
          note={<>Relatório da Qualidade de Serviço da RNT, Quadro B <SourceLink url={trf?.url ?? ''} /></>} />
        <Kpi label="Falhas em subestações" scope="2025 · por 1000 painéis" value={num(sub?.v2025, 2)}
          delta={{ text: `${num(sub?.v2024, 2)} em 2024: mais ${pct(sub?.variacao)}`, tone: 'neutral' }}
          note={<>Com indisponibilidade imediata, Quadro B <SourceLink url={sub?.url ?? ''} /></>} />
        <Kpi label="Disponibilidade mais baixa num trimestre" scope={`Circuitos de linha · ${q2?.t ?? 2}.º trimestre de 2025`} value={pct(factNum(f, 'tdcl_mais_baixo_de_2025_pct'), 2)}
          delta={{ text: `Transformadores: ${pct(factNum(f, 'tdtp_mais_baixo_de_2025_pct'), 2)} no trimestre mais baixo`, tone: 'neutral' }}
          note={<>ERSE, Relatório da Qualidade de Serviço Técnica 2025, Quadro 3-6 <SourceLink url={q2?.url ?? ''} /></>} />
        <Kpi label="Isoladores despoluídos" scope="2025 · contra a poluição industrial e salina" value={num(isoladores?.valor)} unit="apoios"
          delta={{ text: 'Sobretudo nas linhas da Grande Lisboa e do sul', tone: 'neutral' }}
          note={isoladores ? <>Relatório da Qualidade de Serviço da RNT <SourceLink url={isoladores.url} /></> : undefined} />
        <Kpi label="Fugas detetadas pela REN Portgás" scope={`2025 · ${num(factNum(f, 'rede_de_distribuicao_percorrida_na_pesquisa_de_fugas_2025_km'))} km percorridos`} value={num(fugas?.valor)}
          delta={{ text: `${num(factNum(f, 'fugas_na_propria_rede_2025_n'))} na própria rede; ${num(factNum(f, 'fugas_por_100_km_de_rede_secundaria_2025'), 2)} por 100 km de rede secundária (${num(factNum(f, 'fugas_por_100_km_de_rede_secundaria_2024'), 2)} em 2024)`, tone: 'neutral' }}
          note={fugas ? <>Relatório Integrado 2025 <SourceLink url={fugas.url} /></> : undefined} />
        <Kpi label="Falhas de isolamento por km" scope={`2025 · ${num(factNum(f, 'rede_de_aco_com_pesquisa_de_falhas_de_isolamento_2025_km'))} km de rede de aço`} value={num(isol?.valor, 2)}
          delta={{ text: `Média dos quatro anos anteriores: ${num(factNum(f, 'falhas_de_isolamento_por_km_media_dos_quatro_anos_anteriores'), 2)}`, tone: 'neutral' }}
          note={isol ? <>{num(factNum(f, 'falhas_de_isolamento_detetadas_2025_n'))} falhas a reparar, na REN Portgás <SourceLink url={isol.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As taxas de falhas, 2025 face a 2024" ask="fiabilidade" sub="Variação publicada de cada indicador de fiabilidade dos equipamentos da RNT, %"
          legend={<Legend items={[{ label: 'Pior do que em 2024', color: C.alerta }, { label: 'Melhor do que em 2024', color: C.prev }]} />}
          foot={<>As taxas e as suas unidades estão em cada barra. Relatório da Qualidade de Serviço da RNT 2025, Quadro B <SourceLink url={trf?.url ?? ''} /></>}>
          <ChangesChart data={changes} />
        </ChartCard>

        <ChartCard title="Horas de indisponibilidade em cada trimestre de 2025" sub="Soma das horas fora de serviço dos circuitos de linha e dos transformadores de potência da RNT"
          legend={<Legend items={[{ label: 'Circuitos de linha', color: C.hidrica }, { label: 'Transformadores de potência', color: C.carrico }]} />}
          foot={<>A disponibilidade de cada trimestre está em cada barra. ERSE, Quadro 3-6 <SourceLink url={q2?.url ?? ''} /></>}>
          <QuartersChart data={quarters} />
        </ChartCard>

        <ChartCard title="Onde estavam as fugas de 2025" ask="fugas" sub="Fugas detetadas na pesquisa sistemática da rede de distribuição da REN Portgás"
          foot={<>A pesquisa cobriu {num(factNum(f, 'rede_de_distribuicao_percorrida_na_pesquisa_de_fugas_2025_km'))} km em oito concelhos. Relatório Integrado 2025 <SourceLink url={fugas?.url ?? ''} /></>}>
          <BarsChart data={where} unit="Fugas" />
        </ChartCard>

        <ChartCard title="A manutenção das redes de gás" sub="O que o Relatório Integrado 2025 publica sobre a inspeção das infraestruturas de gás">
          <ul className="v-rules">
            {rntg && <li><b>Rede de transporte.</b> Programas plurianuais de integridade: inspeções em linha, inspeções ao revestimento, caracterização de defeitos e tratamento anticorrosivo <SourceLink url={rntg.url} /></li>}
            {ldar && <li><b>Fugas de metano.</b> Duas campanhas LDAR em 2025, de helicóptero e com câmara de infravermelhos, e {num(factNum(f, 'estacoes_da_rede_de_transporte_de_gas_monitorizadas_2025_n'))} estações monitorizadas <SourceLink url={ldar.url} /></li>}
            {julho && <li><b>REN Portgás.</b> A 31 de julho já tinha inspecionado {num(julho.valor)}% da rede prevista para 2025; compromete-se a inspecionar pelo menos {num(factNum(f, 'rede_que_a_ren_portgas_se_compromete_a_inspecionar_em_2026_pelo_menos_pct'))}% da rede em 2026 <SourceLink url={julho.url} /></li>}
          </ul>
        </ChartCard>

        <ChartCard title="O que a REN não publica" sub="Indicadores de gestão de ativos que não estão nos relatórios públicos">
          <p className="v-prose">A REN não publica {factStr(f, 'nao_publicado_texto')}. Esta página mostra o que os relatórios publicam: as taxas de falhas, a indisponibilidade e as ações de manutenção que descrevem.</p>
        </ChartCard>

        <ChecksCard title="As taxas e as pesquisas somam o publicado" checks={checks}
          sub="A disponibilidade recalculada das horas, as variações do Quadro B e as parcelas da pesquisa de fugas e de isolamento" />
        <DiscrepancyCard title="Os relatórios de 2025, lado a lado" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
