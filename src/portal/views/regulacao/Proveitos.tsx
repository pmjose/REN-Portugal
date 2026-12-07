import { useRegulacao } from '../../data/store';
import { num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { PERIOD } from '../../charts/empresa-series';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

export default function Proveitos() {
  const s = useRegulacao();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.proveitos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const total = pub('REG_EE_REN_PP_2026'), tee = pub('REG_EE_TEE_PP_2026'), ggs = pub('REG_EE_GGS_PP_2026'), wacc = pub('REG_EE_WACC_TEE_2026');
  const sector = (setor: string) => d.proveitos.filter(p => p.setor === setor).map(p => ({ label: p.atividade, a: p.anterior, b: p.atual }));
  const series = (setor: string) => {
    const p = d.proveitos.find(x => x.setor === setor);
    return [{ key: 'a', label: p?.periodo_anterior ?? '', color: PERIOD.anterior }, { key: 'b', label: p?.periodo_atual ?? '', color: PERIOD.atual }];
  };
  const checks = d.verificacao.filter(c => c.pagina === 'Proveitos permitidos');
  const sources = d.fontes.filter(x => ['ERSE_EE_PROV26', 'ERSE_GAS_PROV2526'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>Os proveitos permitidos pela ERSE às atividades reguladas da REN: eletricidade em 2026 e gás no ano gás 2025-2026</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Proveitos permitidos na eletricidade" scope="REN · 2026" value={num(total?.valor)} unit="mil €"
          delta={{ text: 'Transporte de energia elétrica e gestão global do sistema', tone: 'neutral' }}
          note={total ? <>ERSE, proveitos permitidos para 2026 <SourceLink url={total.url} /></> : undefined} />
        <Kpi label="Transporte de energia elétrica" scope="2026 · com ajustamentos" value={num(tee?.valor)} unit="mil €"
          delta={{ text: `${pct(pub('REG_EE_TEE_PP_VAR_2026')?.valor, 1)} face a 2025`, tone: 'neutral' }}
          note={tee ? <>Sem os ajustamentos de anos anteriores: {num(pub('REG_EE_TEE_PP_SAJ_2026')?.valor)} mil € <SourceLink url={tee.url} /></> : undefined} />
        <Kpi label="Gestão global do sistema" scope="2026 · com ajustamentos" value={num(ggs?.valor)} unit="mil €"
          delta={{ text: `Mais ${pct(pub('REG_EE_GGS_PP_VAR_2026')?.valor, 1)} do que em 2025`, tone: 'neutral' }}
          note={ggs ? <>ERSE, proveitos permitidos para 2026 <SourceLink url={ggs.url} /></> : undefined} />
        <Kpi label="Taxa de remuneração dos ativos" scope="2026 · transporte e gestão do sistema" value={pct(wacc?.valor, 2)}
          delta={{ text: `${pct(pub('REG_EE_WACC_TEE_2025')?.valor, 2)} nas tarifas de 2025; ${pct(pub('REG_GN_WACC_AP_2526')?.valor, 2)} na alta pressão do gás em 2025-2026`, tone: 'neutral' }}
          note={wacc ? <>O primeiro ano do período de regulação 2026-2029 <SourceLink url={wacc.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Os proveitos permitidos da eletricidade" ask="proveitos-eletricidade" sub="Mil euros por atividade da REN, com ajustamentos, em 2025 e 2026"
          legend={<Legend items={series('Eletricidade').map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>ERSE, dezembro de 2025 <SourceLink url={d.proveitos[0]?.url ?? ''} /></>}>
          <GroupedChart data={sector('Eletricidade')} series={series('Eletricidade')} unit="mil €" digits={0} height={240} />
        </ChartCard>

        <ChartCard title="Os proveitos permitidos do gás" ask="proveitos-gas" sub="Mil euros por atividade e empresa, nos anos gás 2024-2025 e 2025-2026"
          legend={<Legend items={series('Gás').map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>ERSE, junho de 2025. A ERSE já publicou os proveitos do ano gás 2026-2027 (junho de 2026) <SourceLink url={d.proveitos.find(p => p.setor === 'Gás')?.url ?? ''} /></>}>
          <GroupedChart data={sector('Gás')} series={series('Gás')} unit="mil €" digits={0} />
        </ChartCard>

        <ChecksCard title="Os proveitos somam o total da REN" checks={checks} sub="As duas atividades da eletricidade face ao total, e as variações publicadas recalculadas" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
