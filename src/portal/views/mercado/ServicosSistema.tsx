import { useMercado } from '../../data/store';
import { diaAno, diaSemana, factNum, num } from '../../data/fmt';
import { BalancingChart, ReserveDayChart, ReserveMonthChart } from '../../charts/mercado';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

export default function ServicosSistema() {
  const s = useMercado();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const m = s.data;
  const page = m.paginas['servicos-sistema'];
  const f = page.factos;
  const n = (k: string) => factNum(f, k);
  const pub = (nome: string) => m.servicos_factos.find(x => x.nome === nome);
  const cost25 = pub('Custo médio ponderado dos serviços de sistema em 2025');
  const cost24 = pub('Custo médio ponderado dos serviços de sistema em 2024');
  const band = pub('Preço médio da banda de regulação secundária, janeiro a julho de 2025');
  const margins = ['consumo', 'eólica', 'solar'].map(k => m.servicos_factos.find(x => x.nome.startsWith('Reserva mFRR a subir') && x.nome.includes(k)));
  const mfrr = m.regulacao.find(r => r.produto === 'mFRR' && r.ano === 2025);
  const terre = m.regulacao.find(r => r.produto === 'TERRE' && r.ano === 2025);
  const on = m.plataformas.filter(p => p.ligada_em && !p.terminada_em);
  const ended = m.plataformas.filter(p => p.terminada_em);
  const pending = m.plataformas.filter(p => !p.ligada_em);
  const resDay = m.reserva_mfrr[m.reserva_mfrr.length - 1];
  const growth = cost25?.valor != null && cost24?.valor ? (100 * cost25.valor) / cost24.valor - 100 : null;
  const sources = m.fontes.filter(x => ['EM25', 'EM24', 'MPGGS'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={m.meta} published>Relatórios da ERSE de 2024 e 2025 e o Manual de Procedimentos da Gestão Global do Sistema, com os quartos de hora do Data Hub</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Custo dos serviços de sistema" scope="2025, publicado pela ERSE" value={num(cost25?.valor, 2)} unit="€/MWh"
          delta={{ text: `${growth != null ? `+${num(growth, 0)}%` : '—'} face a 2024 (${num(cost24?.valor, 2)} €/MWh)`, tone: 'warn' }}
          note={cost25 ? <>Custo médio ponderado dos mercados de serviços de sistema <SourceLink url={cost25.url} /></> : undefined} />
        <Kpi label="mFRR ativada a subir" scope="2025" value={num(mfrr?.subir_gwh)} unit="GWh"
          delta={{ text: `${num(mfrr?.preco_subir, 2)} €/MWh em média`, tone: 'neutral' }}
          note={`A descer: ${num(mfrr?.descer_gwh)} GWh a ${num(mfrr?.preco_descer, 2)} €/MWh`} />
        <Kpi label="TERRE ativada a subir" scope="2025, último ano da plataforma" value={num(terre?.subir_gwh)} unit="GWh"
          delta={{ text: `${num(terre?.preco_subir, 2)} €/MWh em média`, tone: 'neutral' }}
          note={`A descer: ${num(terre?.descer_gwh)} GWh a ${num(terre?.preco_descer, 2)} €/MWh`} />
        <Kpi label="Plataformas europeias de balanço" scope="Ligação da REN" value={num(on.length)} unit={on.length === 1 ? 'ligada' : 'ligadas'}
          delta={{ text: pending.length ? `Por ligar: ${pending.map(p => p.plataforma).join(', ')}` : 'Todas ligadas', tone: pending.length ? 'warn' : 'good' }}
          note={ended.length ? `${ended.map(p => `${p.plataforma} terminou a ${diaAno(p.terminada_em as string)}`).join('; ')}` : undefined} />
        <Kpi label="Reserva mFRR a subir, parte variável" scope={diaSemana(resDay.d)} value={num(resDay.max)} unit="MW no máximo"
          delta={{ text: `Média ${num(resDay.media)} MW · mínimo ${num(resDay.min)} MW`, tone: 'neutral' }}
          note={`${margins.map(x => `${num(x?.valor)}%`).join(' + ')} do consumo, da eólica e da solar, sobre os valores verificados`} />
        <Kpi label="Banda de regulação secundária" scope="Janeiro a julho de 2025" value={num(band?.valor, 1)} unit="€/MW/h"
          delta={{ text: 'Preço médio da banda (aFRR)', tone: 'neutral' }}
          note={band ? <>Dimensionada para cobrir o desvio histórico em {num(n('afrr_cobertura_desvio_pct'))}% do tempo <SourceLink url={band.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Energia de regulação ativada em Portugal" sub="GWh por produto e ano: a subir acima de zero, a descer abaixo · relatórios da ERSE" ask="regulacao"
          legend={<Legend items={[{ label: 'A subir', color: C.gas }, { label: 'A descer', color: C.hidrica }]} />}
          foot="* Em 2024, a ERSE publicou a reserva de regulação e a mFRR num só valor. A mFRR é a reserva de restabelecimento manual; a TERRE, a de substituição.">
          <BalancingChart data={m.regulacao} />
        </ChartCard>

        <ChartCard title="A parte variável da reserva mFRR ao longo do dia" sub={`${diaSemana(resDay.d)} · MW por quarto de hora, pela regra do Manual de Procedimentos`}
          legend={<Legend items={[{ label: '2% do consumo', color: C.media }, { label: '10% da eólica', color: C.eolica }, { label: '5% da solar', color: C.solar }]} />}
          foot="A REN aplica a regra às previsões, que não são públicas; aqui é aplicada ao consumo e à produção verificados.">
          <ReserveDayChart data={m.reserva_mfrr_dia} />
        </ChartCard>

        <ChartCard title="A mesma reserva, dia a dia" sub={`Últimos ${m.reserva_mfrr.length} dias · MW: média do dia e intervalo entre o mínimo e o máximo`}
          legend={<Legend items={[{ label: 'Média do dia', ink: true }, { label: 'Mínimo a máximo', color: C.band, band: true }]} />}>
          <ReserveMonthChart data={m.reserva_mfrr} />
        </ChartCard>

        <section className="v-card">
          <header className="v-card-head">
            <div>
              <h3 className="v-card-title">As plataformas europeias de energia de balanço</h3>
              <p className="v-card-sub">Onde os operadores europeus trocam energia de regulação, e a ligação da REN a cada uma</p>
            </div>
          </header>
          <div className="v-table-wrap">
            <table className="v-table v-platforms">
              <thead><tr><th>Plataforma</th><th>Produto</th><th>Ligada desde</th><th>Estado</th></tr></thead>
              <tbody>
                {m.plataformas.map(p => (
                  <tr key={p.plataforma}>
                    <td><b>{p.plataforma}</b></td><td>{p.produto}</td>
                    <td>{p.ligada_em ? diaAno(p.ligada_em) : '—'}</td>
                    <td>{p.estado} <SourceLink url={p.url} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      </div>
      <AreaProvenance meta={m.meta} sources={sources} datahub />
    </div>
  );
}
