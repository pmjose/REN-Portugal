import { useGnl } from '../../data/store';
import { factNum, factStr, mesNome, num, pct, signed } from '../../data/fmt';
import { GnlOriginChart, GnlShipsChart } from '../../charts/gnl';
import { C, ORIGIN_COLOUR } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const signedPct = (v: number | null) => (v == null ? '—' : `${signed(v)}%`);

// Unloading, then its delay; filling, then its delay.
const ORDER = ['efetivo de descarga', 'atraso de descarga', 'efetivo de enchimento', 'atraso de enchimento'];

/** ERSE's service indicators for the terminal, one row per indicator and a column per year. */
function TimesTable({ rows }: { rows: { ano: number; indicador: string; tempo: string }[] }) {
  const years = [...new Set(rows.map(r => r.ano))].sort((a, b) => a - b);
  const names = [...new Set(rows.map(r => r.indicador))].sort((a, b) => ORDER.findIndex(o => a.includes(o)) - ORDER.findIndex(o => b.includes(o)));
  return (
    <div className="v-table-wrap">
      <table className="v-table v-times">
        <thead><tr><th>Indicador (hh:mm:ss)</th>{years.map(y => <th key={y} className="is-num">{y}</th>)}</tr></thead>
        <tbody>
          {names.map(n => (
            <tr key={n}><td>{n}</td>{years.map(y => <td key={y} className="is-num">{rows.find(r => r.ano === y && r.indicador === n)?.tempo ?? '—'}</td>)}</tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

export default function Navios() {
  const s = useGnl();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const t = s.data;
  const page = t.paginas.navios;
  const f = page.factos;
  const pub = (id: string) => t.factos_publicados.find(x => x.id === id);
  const month = t.meses[t.meses.length - 1];
  const y = Number(month.m.slice(0, 4));
  const scope = `Janeiro a ${mesNome(month.m)} de ${y}`;
  const y25 = t.anual.find(a => a.ano === 2025);
  const cap = pub('GNL_NAVIOS_ANO_CAP'), ships25 = pub('GNL_NAVIOS_2025'), ship = pub('GNL_NAVIO_MAX'), vol = pub('GNL_VOLUME_2025');
  const ng = pub('GNL_DESCARGAS_NIGERIA_2025'), us = pub('GNL_DESCARGAS_EUA_2025'), ru = pub('GNL_DESCARGAS_RUSSIA_2025');
  const times25 = t.tempos.filter(x => x.ano === 2025);
  const unloadTime = times25.find(x => x.indicador.startsWith('Tempo médio efetivo de descarga'));
  const unloadDelay = times25.find(x => x.indicador.startsWith('Tempo médio de atraso de descarga'));
  const unloadTime24 = t.tempos.find(x => x.ano === 2024 && x.indicador.startsWith('Tempo médio efetivo de descarga'));
  const names = [...new Set(t.origem.map(o => o.origem))].sort((a, b) => t.origem.filter(o => o.origem === b).reduce((s2, o) => s2 + o.gwh, 0) - t.origem.filter(o => o.origem === a).reduce((s2, o) => s2 + o.gwh, 0));
  const checks = t.verificacao.filter(c => c.pagina === 'Navios e descargas');
  const discrepancies = t.discrepancias.filter(d => d.pagina === 'terminal-gnl/navios');
  const sources = t.fontes.filter(x => ['DT25', 'QSG25', 'PDIRG'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={t.meta}>Navios e descargas no terminal de Sines até {mesNome(month.m)} de {y}, do quadro mensal da REN desde 2010</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Navios descarregados no ano" scope={scope} value={num(factNum(f, 'navios_descarregados_no_ano_n'))}
          delta={{ text: `${num(factNum(f, 'navios_descarregados_no_ano_anterior_n'))} no mesmo período de ${y - 1}`, tone: 'neutral' }}
          note={cap ? <>{num(factNum(f, 'navios_ultimos_12_meses_n'))} nos últimos 12 meses, para uma capacidade de {num(cap.valor)} navios por ano <SourceLink url={cap.url} /></> : undefined} />
        <Kpi label="Energia descarregada no ano" scope={scope} value={num(factNum(f, 'energia_descarregada_no_ano_gwh'))} unit="GWh"
          delta={{ text: `${signedPct(factNum(f, 'energia_descarregada_no_ano_var_pct'))} face ao mesmo período de ${y - 1}`, tone: 'neutral' }}
          note={ships25 ? <>Em 2025: {num(ships25.valor)} navios e {num(factNum(f, 'energia_descarregada_2025_twh'), 1)} TWh <SourceLink url={ships25.url} /></> : undefined} />
        <Kpi label="Carga média por navio" scope={`${scope} · cálculo nosso`} value={num(factNum(f, 'carga_media_por_navio_no_ano_gwh_calculado'))} unit="GWh"
          delta={{ text: y25?.gwh_por_navio != null ? `${num(y25.gwh_por_navio)} GWh em 2025` : '—', tone: 'neutral' }}
          note="A energia descarregada a dividir pelo número de navios" />
        <Kpi label="Maior navio que o terminal recebe" scope="PDIRG 2026-2035" value={num(ship?.valor)} unit="m3 de GNL"
          delta={{ text: 'Navios de 40 000 a 216 000 m3', tone: 'neutral' }}
          note={ship ? <>Descarga a {num(pub('GNL_DESCARGA_M3H')?.valor)} m3/h de GNL <SourceLink url={ship.url} /></> : undefined} />
        <Kpi label="Tempo médio de descarga" scope="2025 · ERSE" value={unloadTime?.tempo ?? '—'} unit="h:min:s"
          delta={{ text: unloadDelay ? `Atraso médio: ${unloadDelay.tempo}` : '—', tone: 'neutral' }}
          note={unloadTime24 ? `Em 2024: ${unloadTime24.tempo}` : undefined} />
        <Kpi label="GNL descarregado em volume" scope="2025 · ERSE" value={num(vol?.valor)} unit="m3"
          delta={{ text: ng && us && ru ? `Descargas: Nigéria ${pct(ng.valor, 0)}, Estados Unidos ${pct(us.valor, 0)}, Rússia ${pct(ru.valor, 0)}` : '—', tone: 'neutral' }}
          note={vol ? <>Em número de operações de descarga <SourceLink url={vol.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="Navios descarregados e energia, ano a ano" ask="navios-gnl" sub={`Desde 2010 · navios (barras) e TWh descarregados (linha); ${y}* até ${mesNome(month.m)}`}
          legend={<Legend items={[{ label: 'Navios descarregados', color: C.gnl }, { label: 'Energia descarregada (TWh)', ink: true }]} />}
          foot={`Do quadro mensal do terminal que a REN publica no Data Hub. Recargas de navios no terminal: ${num(t.anual.reduce((s2, a) => s2 + (a.recargas ?? 0), 0))} desde 2010.`}>
          <GnlShipsChart data={t.anual} />
        </ChartCard>

        <ChartCard title="O GNL descarregado, por país de origem" ask="origem-gnl" sub="TWh por ano, do quadro mensal da REN"
          legend={<Legend items={names.map(n => ({ label: n, color: ORIGIN_COLOUR[n] ?? C.outra }))} />}
          foot={`Origem principal em ${y}, em energia: ${factStr(f, 'origem_principal_no_ano')} (${pct(factNum(f, 'origem_principal_no_ano_pct_calculado'))}, cálculo nosso). O peso de cada origem no aprovisionamento, com as interligações, está no Balanço mensal.`}>
          <GnlOriginChart data={t.origem} names={names} />
        </ChartCard>

        <DiscrepancyCard title="A energia descarregada em 2025, nos relatórios" items={discrepancies} />
        <ChartCard wide title="Tempos de descarga e de enchimento, segundo a ERSE" sub="Médias anuais da qualidade de serviço do terminal de GNL"
          foot={<>Relatório da qualidade de serviço técnica do setor do gás 2025 (Quadro 5-1) <SourceLink url={t.fontes.find(x => x.id === 'QSG25')?.url ?? ''} /></>}>
          <TimesTable rows={t.tempos} />
        </ChartCard>

        <ChecksCard title="As descargas coincidem com os Dados Técnicos" checks={checks}
          sub={`O quadro mensal e os dias do Data Hub comparados com os Dados Técnicos 2025 e com o mês de ${mesNome(month.m)}`} />
      </div>
      <AreaProvenance meta={t.meta} sources={sources} datahub />
    </div>
  );
}
