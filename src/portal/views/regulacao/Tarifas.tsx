import { useRegulacao } from '../../data/store';
import { num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const signed = (x: number | null | undefined) => (x == null ? '—' : `${x > 0 ? '+' : ''}${pct(x, 1)}`);

export default function Tarifas() {
  const s = useRegulacao();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.tarifas;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const urt = pub('REG_EE_URT_VAR_2026'), rec = pub('REG_EE_URT_REC_2026'), gas = pub('REG_GN_URT_VAR_2526'), mat = pub('REG_EE_ACESSO_MAT_VAR_2026');
  const rows = (setor: string, tipo: string) => d.tarifas.filter(t => t.setor === setor && t.tipo === tipo).map(t => ({ label: t.tarifa, v: t.var_pct }));
  const checks = d.verificacao.filter(c => c.pagina === 'Tarifas');
  const sources = d.fontes.filter(x => ['ERSE_EE_TAR26', 'ERSE_GAS_TAR2526'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>As tarifas das infraestruturas da REN e as tarifas de acesso às redes, como a ERSE as fixou para 2026 e para o ano gás 2025-2026</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Tarifa de Uso da Rede de Transporte" scope="Eletricidade · 2026 face a 2025" value={signed(urt?.valor)}
          delta={{ text: `Tarifa de Uso Global do Sistema: ${signed(pub('REG_EE_UGS_VAR_2026')?.valor)}`, tone: 'neutral' }}
          note={urt ? <>ERSE, tarifas de 2026 <SourceLink url={urt.url} /></> : undefined} />
        <Kpi label="Proveitos a recuperar pela tarifa URT" scope="Eletricidade · 2026" value={num(rec?.valor)} unit="mil €"
          delta={{ text: `${num(pub('REG_EE_URT_REC_2025')?.valor)} mil € nas tarifas de 2025 (${signed(pub('REG_EE_URT_REC_VAR_2026')?.valor)})`, tone: 'neutral' }}
          note={rec ? <>ERSE, tarifas de 2026 <SourceLink url={rec.url} /></> : undefined} />
        <Kpi label="Tarifa de transporte de gás" scope="Ano gás 2025-2026 face a 2024-2025" value={signed(gas?.valor)}
          delta={{ text: `Terminal de GNL e armazenamento subterrâneo: ${signed(pub('REG_GN_TERMINAL_VAR_2526')?.valor)}`, tone: 'neutral' }}
          note={gas ? <>ERSE, tarifas do ano gás 2025-2026 <SourceLink url={gas.url} /></> : undefined} />
        <Kpi label="Acesso às redes em muito alta tensão" scope="Eletricidade · 2026 face a 2025" value={signed(mat?.valor)}
          delta={{ text: `Em baixa tensão normal: ${signed(pub('REG_EE_ACESSO_BTN_VAR_2026')?.valor)}`, tone: 'neutral' }}
          note={mat ? <>ERSE, tarifas de 2026 <SourceLink url={mat.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As tarifas das infraestruturas de gás" ask="tarifas-gas" sub="Variação no ano gás 2025-2026 face a 2024-2025, %"
          foot={<>ERSE, junho de 2025. A ERSE já publicou os proveitos do ano gás 2026-2027 <SourceLink url={d.tarifas.find(t => t.setor === 'Gás')?.url ?? ''} /></>}>
          <GroupedChart data={rows('Gás', 'Infraestrutura')} series={[{ key: 'v', label: 'Variação', color: C.gas }]} unit="%" height={240} />
        </ChartCard>

        <ChartCard title="As tarifas de acesso às redes de eletricidade" ask="tarifas-acesso" sub="Variação em 2026 face a 2025, por nível de tensão, %"
          foot={<>MAT: muito alta tensão; AT: alta; MT: média; BTE: baixa tensão especial; BTN: baixa tensão normal. ERSE, dezembro de 2025 <SourceLink url={d.tarifas.find(t => t.tarifa === 'MAT')?.url ?? ''} /></>}>
          <GroupedChart data={rows('Eletricidade', 'Acesso')} series={[{ key: 'v', label: 'Variação', color: C.hidrica }]} unit="%" height={240} />
        </ChartCard>

        <ChartCard title="As tarifas de acesso às redes de gás" sub="Variação no ano gás 2025-2026 face a 2024-2025, por tipo de cliente, %"
          foot={<>AP: clientes em alta pressão, acima de 50 milhões de m3 por ano; MP e BP&gt;: acima de 10 000 m3 por ano; BP&lt;: abaixo de 10 000 m3 por ano. ERSE <SourceLink url={d.tarifas.find(t => t.tarifa === 'AP')?.url ?? ''} /></>}>
          <GroupedChart data={rows('Gás', 'Acesso')} series={[{ key: 'v', label: 'Variação', color: C.gas }]} unit="%" height={240} />
        </ChartCard>

        <ChecksCard title="Os proveitos a recuperar, recalculados" checks={checks} sub="As variações publicadas dos proveitos das tarifas de URT e de UGS da REN, recalculadas dos valores" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
