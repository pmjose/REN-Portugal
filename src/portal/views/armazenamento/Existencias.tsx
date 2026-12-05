import { useArmazenamento } from '../../data/store';
import { dia, factNum, factStr, mes, num, pct } from '../../data/fmt';
import { NovemberFillChart, StockRangeChart, StorageMonthEndChart } from '../../charts/gnl';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

/** REN Armazenagem's commercial balance at each year's end, without the cushion gas (Relatório Integrado 2025). */
function CommercialTable({ rows }: { rows: { ano: number; existencia: number; media_diaria: number }[] }) {
  return (
    <div className="v-table-wrap">
      <table className="v-table v-commercial">
        <thead><tr><th>Ano</th><th className="is-num">Existência no fim do ano, GWh</th><th className="is-num">Média diária, GWh</th></tr></thead>
        <tbody>{[...rows].reverse().map(r => <tr key={r.ano}><td>{r.ano}</td><td className="is-num">{num(r.existencia)}</td><td className="is-num">{num(r.media_diaria)}</td></tr>)}</tbody>
      </table>
    </div>
  );
}

export default function ArmExistencias() {
  const s = useArmazenamento();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const a = s.data;
  const page = a.paginas.existencias;
  const f = page.factos;
  const pub = (id: string) => a.factos_publicados.find(x => x.id === id);
  const day = a.dias[a.dias.length - 1];
  const y = Number(day.d.slice(0, 4));
  const month = a.meses[a.meses.length - 1];
  const comercial = pub('ARM_COMERCIAL'), fisica = pub('ARM_CAPACIDADE_PDIRG'), fisicaRi = pub('ARM_CAPACIDADE_RI'), nov25 = pub('ARM_ENCHIMENTO_1NOV_2025'), meta = pub('ARM_META_UE');
  const dez = pub('ARM_31DEZ_2025'), dias = pub('ARM_DIAS_CONSUMO');
  const refs = [
    ...(comercial?.valor != null ? [{ y: comercial.valor, label: `Capacidade comercial: ${num(comercial.valor)} GWh`, color: C.media }] : []),
    ...(fisica?.valor != null ? [{ y: fisica.valor, label: `Seis cavidades: ${num(fisica.valor)} GWh`, color: C.alerta }] : []),
  ];
  const checks = a.verificacao.filter(c => c.pagina === 'Existências');
  const discrepancies = a.discrepancias.filter(d => d.pagina === 'armazenamento/existencias');
  const sources = a.fontes.filter(x => ['BI4T25', 'PDIRG', 'RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={a.meta}>Existências no armazenamento do Carriço até {dia(day.d)}, dados diários do Data Hub desde 2010</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Gás armazenado no fim do mês" scope={`Fim de ${mes(month.m)}`} value={num(factNum(f, 'existencias_no_fim_do_mes_gwh'))} unit="GWh"
          delta={{ text: `${pct(factNum(f, 'existencias_no_fim_do_mes_pct'))} da capacidade comercial`, tone: 'neutral' }}
          note={`${num(factNum(f, 'existencias_no_fim_do_mes_ano_anterior_gwh'))} GWh (${pct(factNum(f, 'existencias_no_fim_do_mes_ano_anterior_pct'))}) no fim de ${factStr(f, 'mes_ano_anterior_texto')}`} />
        <Kpi label="Enchimento a 1 de novembro" scope={String(y)} value={pct(factNum(f, 'enchimento_a_1_de_novembro_do_ano_pct'))}
          delta={{ text: meta ? `Meta europeia: ${pct(meta.valor, 0)} a 1 de novembro` : '—', tone: 'neutral' }}
          note={nov25 ? <>{pct(nov25.valor)} em 2025, segundo a ERSE <SourceLink url={nov25.url} /></> : undefined} />
        <Kpi label="Capacidade comercial" scope="Produto anual de armazenamento · ERSE" value={num(comercial?.valor)} unit="GWh"
          delta={{ text: fisica ? `As seis cavidades guardam ${num(fisica.valor)} GWh` : '—', tone: 'neutral' }}
          note={comercial ? <>A percentagem do Data Hub divide por esta capacidade, não pela das cavidades <SourceLink url={comercial.url} /></> : undefined} />
        <Kpi label="Dias acima da capacidade comercial" scope={`1 de janeiro a ${dia(day.d)}`} value={num(factNum(f, 'dias_acima_de_100_pct_no_ano_n'))} unit="dias"
          delta={{ text: 'Com o Data Hub acima de 100%', tone: 'neutral' }}
          note="Gás armazenado acima da capacidade disponível para fins comerciais no produto anual" />
        <Kpi label="Maior existência desde 2010" scope="Série diária do Data Hub" value={num(factNum(f, 'maior_existencia_desde_2010_gwh'))} unit="GWh"
          delta={{ text: factStr(f, 'maior_existencia_desde_2010_dia_texto') || '—', tone: 'neutral' }}
          note={fisica && fisicaRi ? `As seis cavidades: ${num(fisica.valor)} GWh no PDIRG, ${num(fisicaRi.valor)} GWh no Relatório Integrado` : undefined} />
        <Kpi label="Dias de consumo armazenados" scope="31 de dezembro de 2025 · ERSE" value={num(dias?.valor)} unit="dias"
          delta={{ text: dez ? `${pct(dez.valor)} da capacidade comercial` : '—', tone: 'neutral' }}
          note={dez ? <>De consumo médio nacional <SourceLink url={dez.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="O enchimento do Carriço ao longo do ano" ask="enchimento" sub={`${y} e ${y - 1} dia a dia, e o mínimo e o máximo de cada dia de 2015 a ${y - 1}, GWh`}
          legend={<Legend items={[{ label: String(y), ink: true }, { label: String(y - 1), color: C.backtest, dash: true }, { label: `2015 a ${y - 1}`, color: C.media, band: true }]} />}
          foot="Desde 2015, com seis cavidades. As linhas a tracejado são a capacidade disponível para fins comerciais (ERSE) e a capacidade das cavidades (PDIRG 2026-2035).">
          <StockRangeChart years={a.enchimento} current={y} from={2015} refs={refs} />
        </ChartCard>

        <ChartCard title="Existências no fim de cada mês desde 2010" ask="existencias-arm" sub="GWh, do quadro mensal da REN, e a capacidade em que assenta a percentagem"
          legend={<Legend items={[{ label: 'Existências', color: C.carrico }, { label: 'Capacidade em que assenta a % (cálculo nosso)', color: C.media, dash: true }]} />}
          foot="A capacidade em que assenta a percentagem é recuperada dos dois valores que o Data Hub dá em cada dia: sobe com as cavidades de 2014 e 2015.">
          <StorageMonthEndChart data={a.meses} referencia={a.referencia} />
        </ChartCard>

        <ChartCard title="O enchimento a 1 de novembro, ano a ano" sub="% da capacidade comercial em cada 1 de novembro desde 2010"
          foot={meta ? `A meta europeia de enchimento a 1 de novembro é de ${num(meta.valor)}% em 2025.` : undefined}>
          <NovemberFillChart data={a.novembro} target={meta?.valor ?? null} />
        </ChartCard>

        <ChartCard title="O balanço comercial da REN Armazenagem" sub="Gás armazenado no fim de cada ano e média diária, sem cushion gas, GWh"
          foot={<>Relatório Integrado 2025 <SourceLink url={a.comercial[0]?.url ?? ''} /></>}>
          <CommercialTable rows={a.comercial} />
        </ChartCard>

        <DiscrepancyCard title="O gás armazenado no fim de 2025, nos relatórios" items={discrepancies} />
        <ChecksCard title="O enchimento coincide com a ERSE" checks={checks}
          sub="Os dias do Data Hub comparados com os valores do boletim das infraestruturas de gás da ERSE" />
      </div>
      <AreaProvenance meta={a.meta} sources={sources} datahub />
    </div>
  );
}
