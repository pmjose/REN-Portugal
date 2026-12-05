import type { Mercado } from '../../data/types';
import { useMercado } from '../../data/store';
import { diaAno, factNum, factStr, mes, num, pct } from '../../data/fmt';
import { CapacityChart, DailyFlowsChart, FlowProfileChart } from '../../charts/mercado';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

type Line = Mercado['linhas'][number];
// «2025» (in service at the end of 2025) or a date; the newest line first.
const since = (l: Line) => (l.em_servico.length > 4 ? diaAno(l.em_servico) : `em serviço no fim de ${l.em_servico}`);

export default function Interligacoes() {
  const s = useMercado();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const m = s.data;
  const page = m.paginas.interligacoes;
  const f = page.factos;
  const n = (k: string) => factNum(f, k);
  const year = m.meta.ano;
  const pub = (nome: string) => m.factos_publicados.find(x => x.nome === nome);
  const minimum = pub('Mínimo acordado em Cimeira Ibérica, nos dois sentidos');
  const lines = [...m.linhas].sort((a, b) => b.em_servico.localeCompare(a.em_servico) || b.kv - a.kv || a.linha.localeCompare(b.linha, 'pt'));
  const newest = lines[0];
  const newMonth = newest.em_servico.length > 4 ? `${newest.em_servico.slice(0, 7)}-01` : null;
  const exportHours = factStr(f, 'horas_do_dia_exportadoras_em_media');
  const nExportHours = n('horas_do_dia_exportadoras_em_media_n') ?? 0;
  const checks = m.verificacao.filter(c => c.nome.startsWith('Saldo importador'));
  const sources = m.fontes.filter(x => ['CI25', 'INAUG'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={m.meta}>Capacidade e trocas físicas do Data Hub até {mes(m.meta.mes)}, com as linhas e os valores de 2025 publicados pela REN</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Linhas de interligação" scope="Com Espanha, em serviço" value={num(n('linhas_interligacao'))}
          delta={{ text: `A mais recente: ${newest.linha}, ${since(newest)}`, tone: 'good' }}
          note={`${num(n('linhas_interligacao_400kv'))} a 400 kV e ${num(n('linhas_interligacao_220kv'))} a 220 kV`} />
        <Kpi label="Hora de maior importação" scope={`Média de cada hora do dia, ${year}`} value={`${num(n('hora_maior_importacao_media'))}h`}
          delta={{ text: `${num(n('importacao_media_maxima_mw'))} MW importados em média`, tone: 'neutral' }}
          note={`A exportação é maior às ${num(n('hora_maior_exportacao_media'))}h: ${num(n('exportacao_media_maxima_mw'))} MW em média`} />
        <Kpi label="Tempo a exportar" scope="Últimos 365 dias" value={pct(n('pct_tempo_exportador_365d'), 0)}
          delta={{ text: 'dos quartos de hora com saldo exportador', tone: 'neutral' }}
          note={nExportHours ? `Em média, Portugal exporta mais do que importa só ${nExportHours === 1 ? 'à hora' : 'às horas'} das ${exportHours}` : 'Em média, Portugal importa a todas as horas do dia'} />
        <Kpi label="Saldo importador de 2025" scope="Caracterização das Interligações, REN" value={num(n('saldo_importador_2025_gwh'))} unit="GWh"
          delta={{ text: checks.every(c => c.ok) ? 'Igual ao saldo do balanço mensal no Data Hub' : 'Diferente do balanço mensal no Data Hub', tone: checks.every(c => c.ok) ? 'good' : 'bad' }}
          note="Importação menos exportação ao longo do ano" />
        <Kpi label="Capacidade média de 2025" scope="Dias úteis, publicada pela REN" value={num(n('capacidade_importacao_media_2025_publicada_mw'))} unit="MW"
          delta={{ text: `Importação; exportação ${num(n('capacidade_exportacao_media_2025_publicada_mw'))} MW`, tone: 'neutral' }}
          note={minimum ? <>Mínimo acordado na Cimeira Ibérica: {num(minimum.valor)} MW nos dois sentidos <SourceLink url={minimum.url} /></> : undefined} />
        <Kpi label="Mês com menos capacidade" scope="Desde janeiro de 2023" value={num(n('capacidade_importacao_minima_mw'))} unit="MW"
          delta={{ text: factStr(f, 'capacidade_importacao_minima_mes_texto'), tone: 'warn' }}
          note="Capacidade comercial média de importação no mês" />
      </div>

      <div className="v-grid">
        <ChartCard wide title="Capacidade comercial de interligação, mês a mês" ask="capacidade"
          sub={`${mes(m.precos[0].m)} a ${mes(m.precos[m.precos.length - 1].m)} · MW médios oferecidos ao mercado em cada sentido`}
          legend={<Legend items={[{ label: 'Espanha → Portugal', color: C.importacao }, { label: 'Portugal → Espanha', color: C.eolica }]} />}
          foot={`${newest.linha} entrou em serviço a ${diaAno(newest.em_servico.length > 4 ? newest.em_servico : `${newest.em_servico}-12-31`)}; a REN estima mais ${num(n('aumento_capacidade_nova_linha_mw'))} MW de capacidade com ela.`}>
          <CapacityChart data={m.precos} minimum={minimum?.valor ?? null} newLine={newMonth} />
        </ChartCard>

        <ChartCard title="As trocas ao longo do dia" sub={`Média de cada hora do dia em ${year}, MW: importação acima de zero, exportação abaixo`} ask="perfil-trocas"
          legend={<Legend items={[{ label: 'Importação', color: C.importacao }, { label: 'Exportação', color: C.eolica }]} />}>
          <FlowProfileChart data={m.perfil_trocas} year={year} />
        </ChartCard>

        <ChartCard title="Importação e exportação, dia a dia" sub="Últimos 365 dias · trocas físicas com Espanha, GWh por dia"
          legend={<Legend items={[{ label: 'Importação', color: C.importacao }, { label: 'Exportação', color: C.eolica }]} />}>
          <DailyFlowsChart data={m.trocas} />
        </ChartCard>

        <section className="v-card is-wide">
          <header className="v-card-head">
            <div>
              <h3 className="v-card-title">As linhas de interligação com Espanha</h3>
              <p className="v-card-sub">As {lines.length} linhas de muito alta tensão entre as redes portuguesa e espanhola, com a zona da fronteira</p>
            </div>
          </header>
          <div className="v-table-wrap">
            <table className="v-table v-lines">
              <thead><tr><th>Linha</th><th>Tensão</th><th>Zona</th><th>Em serviço</th><th>Fonte</th></tr></thead>
              <tbody>
                {lines.map(l => (
                  <tr key={l.linha}>
                    <td><b>{l.linha}</b>{l === newest ? <span className="v-pill is-good">Nova</span> : null}</td>
                    <td>{l.kv} kV</td><td>{l.zona}</td><td>{since(l)}</td>
                    <td><SourceLink url={l.url} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>

        <ChecksCard title="O saldo importador coincide com o balanço da REN" checks={checks}
          sub="O saldo de 2025 publicado na Caracterização das Interligações, comparado com a soma dos meses do balanço no Data Hub" />
      </div>
      <AreaProvenance meta={m.meta} sources={sources} datahub />
    </div>
  );
}
