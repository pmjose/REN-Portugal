import { useCompras } from '../../data/store';
import { num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const BUYERS = [{ key: 'grupo', label: 'Grupo REN', color: C.hidrica }, { key: 'dc', label: 'Direção de Compras', color: C.anterior }];

export default function Despesa() {
  const s = useCompras();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.despesa;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const vol = pub('COM_VOLUME_2025'), dc = pub('COM_VOLUME_DC_2025'), pag = pub('COM_PAGAMENTO_DIAS'), loc = pub('COM_LOCAIS_PT');
  const volumes = d.anos.map(a => ({ label: String(a.ano), grupo: a.volume, dc: a.volume_dc }));
  const processes = d.anos.map(a => ({ label: String(a.ano), grupo: a.processos, dc: a.processos_dc }));
  const checks = d.verificacao.filter(c => c.pagina === 'Despesa');
  const sources = d.fontes.filter(x => ['RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>As compras do Grupo REN de 2023 a 2025: o volume, os processos adjudicados, o pagamento e os fornecedores locais</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Volume global de compras" scope="2025 · Grupo REN" value={num(vol?.valor)} unit="M€"
          delta={{ text: `Menos ${pct(Math.abs(pub('COM_VOLUME_VAR')?.valor ?? 0), 0)} do que em 2024`, tone: 'neutral' }}
          note={vol ? <>{num(pub('COM_PROCESSOS_2025')?.valor)} processos de compra adjudicados <SourceLink url={vol.url} /></> : undefined} />
        <Kpi label="Compras da Direção de Compras" scope="2025" value={num(dc?.valor)} unit="M€"
          delta={{ text: `Menos ${pct(Math.abs(pub('COM_VOLUME_DC_VAR')?.valor ?? 0), 0)} do que em 2024`, tone: 'neutral' }}
          note={dc ? <>{num(pub('COM_PROCESSOS_DC_2025')?.valor)} processos adjudicados <SourceLink url={dc.url} /></> : undefined} />
        <Kpi label="Tempo médio de pagamento" scope="2025 · faturas de fornecedores" value={num(pag?.valor)} unit="dias"
          delta={{ text: 'A maioria das faturas tem prazos de 30 e 60 dias', tone: 'neutral' }}
          note={pag ? <>Não detalhado por categoria de fornecedores <SourceLink url={pag.url} /></> : undefined} />
        <Kpi label="Compras a fornecedores locais" scope="2025 · Portugal" value={pct(loc?.valor, 1)}
          delta={{ text: `${pct(pub('COM_LOCAIS_CL')?.valor, 1)} no Chile`, tone: 'neutral' }}
          note={loc ? <>Relatório Integrado 2025, cadeia de fornecimento <SourceLink url={loc.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="O volume de compras, 2023 a 2025" ask="compras-volume" sub="M€ por ano: o Grupo REN e a sua Direção de Compras"
          legend={<Legend items={BUYERS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Relatório Integrado 2025, caracterização das compras <SourceLink url={d.anos[0]?.url ?? ''} /></>}>
          <GroupedChart data={volumes} series={BUYERS} unit="M€" digits={0} />
        </ChartCard>

        <ChartCard title="Os processos de compra adjudicados" ask="compras-processos" sub="Processos por ano: o Grupo REN e a sua Direção de Compras"
          legend={<Legend items={BUYERS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Relatório Integrado 2025 <SourceLink url={d.anos[0]?.url ?? ''} /></>}>
          <GroupedChart data={processes} series={BUYERS} unit="processos" digits={0} />
        </ChartCard>

        <ChecksCard title="As variações publicadas, recalculadas" checks={checks} sub="As variações de 2024 para 2025 do volume e dos processos, face aos valores de cada ano" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
