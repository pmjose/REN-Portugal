import { useSustentabilidade } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const TOTAL = [{ key: 'total', label: 'Consumo total', color: C.hidrica }, { key: 'perdas', label: 'Perdas na rede de transporte de eletricidade', color: C.anterior }];

export default function EnergiaAgua() {
  const s = useSustentabilidade();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas['energia-agua'];
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const tot = pub('SUS_ENERGIA_2025'), op = pub('SUS_ENERGIA_OP_2025'), ren = pub('SUS_ENERGIA_RENOVAVEL_2025'), agua = pub('SUS_AGUA_2025'), auto = pub('SUS_AUTOCONSUMO_MW'), frota = pub('SUS_FROTA_ELETRIFICADA');
  const ownUse = d.energia.map(e => ({ label: String(e.ano), mwh: e.sem_perdas_mwh }));
  const water = d.agua.map(a => ({ label: String(a.ano), m3: a.consumo_m3 }));
  const totals = d.energia.filter(e => e.total_mwh != null).map(e => ({ label: String(e.ano), total: e.total_mwh, perdas: e.perdas_mwh }));
  const checks = d.verificacao.filter(c => c.pagina === 'Energia e água');
  const sources = d.fontes.filter(x => ['RI25', 'RI24', 'R9M26'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>O consumo de energia da REN, as perdas na rede elétrica, a energia renovável e a água consumida</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Consumo de energia da REN" scope="2025 · com as perdas na rede" value={num(tot?.valor)} unit="MWh"
          delta={{ text: `Mais ${num(factNum(f, 'aumento_do_consumo_de_energia_em_2025_mwh'))} MWh do que em 2024`, tone: 'neutral' }}
          note={tot ? <>{pct(factNum(f, 'peso_das_perdas_na_rede_eletrica_no_consumo_de_energia_2025_pct'), 0)} são perdas na rede de transporte de eletricidade <SourceLink url={tot.url} /></> : undefined} />
        <Kpi label="Consumo sem as perdas na rede" scope="2025 · sem a produção renovável" value={num(op?.valor)} unit="MWh"
          delta={{ text: `Menos ${pct(factNum(f, 'reducao_do_consumo_sem_perdas_face_a_2021_pct'), 0)} do que em 2021; compromisso de menos ${pct(factNum(f, 'reducao_comprometida_do_consumo_sem_perdas_ate_2030_face_a_2021_pct'), 0)} até 2030`, tone: 'neutral' }}
          note={op ? <>Relatório Integrado 2025, consumo de energia <SourceLink url={op.url} /></> : undefined} />
        <Kpi label="Energia renovável no consumo" scope="2025 · de toda a energia consumida" value={pct(ren?.valor, 0)}
          delta={{ text: `${pct(factNum(f, 'energia_renovavel_no_consumo_2024_pct'), 0)} em 2024`, tone: 'neutral' }}
          note={ren ? <>Com a quota renovável de cada país e as Garantias de Origem <SourceLink url={ren.url} /></> : undefined} />
        <Kpi label="Água consumida" scope="2025 · rede pública e furos" value={num(agua?.valor)} unit="m3"
          delta={{ text: `Menos ${pct(factNum(f, 'reducao_da_agua_face_a_2022_pct'), 0)} do que em 2022; compromisso de menos ${pct(factNum(f, 'reducao_comprometida_da_agua_ate_2030_face_a_2022_pct'), 0)} até 2030`, tone: 'neutral' }}
          note={agua ? <>A água do mar do terminal de Sines é captada e devolvida <SourceLink url={agua.url} /></> : undefined} />
        <Kpi label="Autoconsumo renovável" scope="Capacidade instalada" value={num(auto?.valor, 2)} unit="MW"
          delta={{ text: `${num(factNum(f, 'capacidade_de_autoconsumo_instalada_em_2025_mw'), 1)} MW instalados em 2025; compromisso de ${num(factNum(f, 'compromisso_de_autoconsumo_ate_2030_mw'))} MW até 2030`, tone: 'neutral' }}
          note={auto ? <>Relatório Integrado 2025 <SourceLink url={auto.url} /></> : undefined} />
        <Kpi label="Frota eletrificada" scope="2025" value={pct(frota?.valor, 0)}
          delta={{ text: 'Compromisso de 80% até 2030', tone: 'neutral' }}
          note={pub('SUS_FROTA_9M26') ? <>{pct(pub('SUS_FROTA_9M26')?.valor, 0)} em setembro de 2026 <SourceLink url={pub('SUS_FROTA_9M26')?.url ?? ''} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="O consumo sem as perdas, 2021 a 2025" ask="energia-consumo" sub="MWh, sem as perdas na rede elétrica e sem a produção renovável para autoconsumo"
          foot={<>É este o consumo do compromisso de 2030. Relatório Integrado 2025 <SourceLink url={d.energia[0]?.url ?? ''} /></>}>
          <GroupedChart data={ownUse} series={[{ key: 'mwh', label: 'Consumo de energia', color: C.hidrica }]} unit="MWh" digits={0} height={240} />
        </ChartCard>

        <ChartCard title="A água consumida, 2022 a 2025" ask="agua-consumo" sub="m3; 2022 é o ano base do compromisso de 2030"
          foot={<>2022 do Relatório Integrado 2024; 2023 a 2025 do Relatório Integrado 2025 <SourceLink url={d.agua.at(-1)?.url ?? ''} /></>}>
          <GroupedChart data={water} series={[{ key: 'm3', label: 'Água consumida', color: C.eolica }]} unit="m3" digits={0} height={240} />
        </ChartCard>

        <ChartCard title="O consumo de energia e as perdas na rede" sub="MWh em 2023, 2024 e 2025"
          legend={<Legend items={TOTAL.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>As perdas crescem com a energia transportada na RNT, {num(factNum(f, 'energia_transportada_na_rnt_2025_twh'), 1)} TWh em 2025. Relatório Integrado 2025 <SourceLink url={d.energia.at(-1)?.url ?? ''} /></>}>
          <GroupedChart data={totals} series={TOTAL} unit="MWh" digits={0} height={240} />
        </ChartCard>

        <ChecksCard title="A energia e a água somam os totais" checks={checks}
          sub="O consumo sem as perdas recalculado do total, a variação face a 2021 e a água por origem face ao total" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
