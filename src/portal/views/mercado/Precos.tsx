import { useMercado } from '../../data/store';
import { factNum, factStr, mes, mesNome, num, pct, qty, signed } from '../../data/fmt';
import { HourlyPriceChart, MonthlyPriceChart, PriceExtremesChart, PriceRenewablesChart } from '../../charts/mercado';
import { C, yearColour } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard } from '../area-kit';

export default function Precos() {
  const s = useMercado();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const m = s.data;
  const page = m.paginas.precos;
  const f = page.factos;
  const n = (k: string) => factNum(f, k);
  const year = m.meta.ano;
  const last = m.precos[m.precos.length - 1];
  const ytd = `Janeiro a ${mesNome(m.meta.mes)} de ${year}`;
  const top = m.precos.reduce((b, p) => ((p.pt ?? 0) > (b.pt ?? 0) ? p : b), m.precos[0]);
  const cheap = n('hora_do_dia_mais_barata_em_media');
  const dear = n('hora_do_dia_mais_cara_em_media');
  const ratio = n('preco_medio_hora_mais_cara_eur_mwh') != null && n('preco_medio_hora_mais_barata_eur_mwh') ? (n('preco_medio_hora_mais_cara_eur_mwh') as number) / (n('preco_medio_hora_mais_barata_eur_mwh') as number) : null;
  const years = [...new Set(m.perfil_precos.map(p => p.ano))].sort();
  const drivers = m.precos_drivers.filter(d => d.pt != null && d.renovavel_pct != null);
  const checks = m.verificacao.filter(c => /preço|separação/i.test(c.nome));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={m.meta}>Preços do mercado diário em Portugal e Espanha, publicados pela REN no Data Hub, até {mes(last.m)}</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Horas de preço nulo ou negativo" scope={ytd} value={qty(n('horas_preco_nulo_ou_negativo_ano'))} unit="horas"
          delta={{ text: `${year - 1}: ${qty(n('horas_preco_nulo_ou_negativo_mesmo_periodo_ano_anterior'))} horas no mesmo período`, tone: 'warn' }}
          note={`Das quais ${qty(n('horas_preco_negativo_ano'))} com preço negativo`} />
        <Kpi label="Horas a 200 €/MWh ou mais" scope={ytd} value={qty(n('horas_preco_200_ou_mais_ano'))} unit="horas"
          delta={{ text: `${year - 1}: ${qty(n('horas_preco_200_ou_mais_mesmo_periodo_ano_anterior'))} horas no mesmo período`, tone: 'warn' }}
          note={`Máximo do ano: ${num(n('preco_maximo_ano_eur_mwh'))} €/MWh em ${num(n('preco_maximo_ano_periodos_n'))} quartos de hora, a ${factStr(f, 'preco_maximo_ano_dias_texto')}`} />
        <Kpi label="Preço ponderado pelo consumo" scope={mes(last.m)} value={num(last.ponderado, 2)} unit="€/MWh"
          delta={{ text: `${signed(last.ponderado != null && last.pt != null ? last.ponderado - last.pt : null, 2)} €/MWh face à média simples (${num(last.pt, 2)})`, tone: 'neutral' }}
          note="Cálculo nosso: cada período pesa o consumo desse período" />
        <Kpi label="Hora do dia mais barata" scope={`Média de ${year}, hora de Lisboa`} value={cheap != null ? `${cheap}h` : '—'}
          delta={{ text: `${num(n('preco_medio_hora_mais_barata_eur_mwh'), 2)} €/MWh em média`, tone: 'good' }}
          note={`Preço nulo ou negativo em ${pct(n('pct_preco_nulo_ou_negativo_hora_mais_barata'))} das vezes a esta hora`} />
        <Kpi label="Hora do dia mais cara" scope={`Média de ${year}, hora de Lisboa`} value={dear != null ? `${dear}h` : '—'}
          delta={{ text: `${num(n('preco_medio_hora_mais_cara_eur_mwh'), 2)} €/MWh em média`, tone: 'warn' }}
          note={ratio != null ? `${num(ratio, 1)} vezes o preço médio das ${cheap}h` : undefined} />
        <Kpi label="Efeito das renováveis no preço" scope={`Preços diários de ${year}`} value={signed(n('variacao_preco_por_ponto_renovavel_eur_mwh'), 2)} unit="€/MWh"
          delta={{ text: 'Por cada ponto percentual a mais de renováveis no abastecimento', tone: 'neutral' }}
          note={`Regressão linear, R² ${num(n('r2_preco_renovavel'), 2)}: o gás e a procura também pesam`} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="Preço médio mensal desde 2011: Portugal e Espanha" ask="precos-historico"
          sub={`${mes(m.precos[0].m)} a ${mes(last.m)} · €/MWh, média simples de cada mês publicada pela REN`}
          legend={<Legend items={[{ label: 'Portugal', color: C.pt }, { label: 'Espanha', color: C.es, dash: true }]} />}
          foot={`Máximo mensal em Portugal: ${num(top.pt, 2)} €/MWh, em ${mes(top.m)}. Nos meses sem separação de mercado os dois preços coincidem.`}>
          <MonthlyPriceChart data={m.precos} />
        </ChartCard>

        <ChartCard title="Horas de preço extremo, mês a mês" sub="Desde janeiro de 2023 · a 200 €/MWh ou mais acima de zero; nulas e negativas abaixo" ask="precos-nulos"
          legend={<Legend items={[{ label: 'A 200 €/MWh ou mais', color: C.gas }, { label: 'Preço nulo', color: C.anterior }, { label: 'Preço negativo', color: C.alerta }]} />}
          foot="Horas de mercado: desde 1 de outubro de 2025 cada período é um quarto de hora e conta como 0,25 horas.">
          <PriceExtremesChart data={m.precos} />
        </ChartCard>

        <ChartCard title="O preço ao longo do dia" sub="Preço médio de cada hora do dia, hora de Lisboa, por ano" ask="perfil-precos"
          legend={<Legend items={years.map((y, i) => ({ label: String(y), color: yearColour(i, years.length) }))} />}>
          <HourlyPriceChart data={m.perfil_precos} />
        </ChartCard>

        <ChartCard wide title="Preço diário e renováveis no abastecimento" sub={`${drivers.length} dias desde ${drivers[0] ? mes(drivers[0].d) : '—'} · €/MWh e % renovável do abastecimento, pelo método da REN`}
          legend={<Legend items={[{ label: String(year), color: C.pt }, { label: String(year - 1), color: C.anterior }, { label: `Reta de ${year}`, color: C.alerta, dash: true }]} />}
          foot={`Em ${year}, cada ponto percentual a mais de renováveis baixa o preço do dia em ${num(Math.abs(n('variacao_preco_por_ponto_renovavel_eur_mwh') ?? 0), 2)} €/MWh, em média; a reta explica ${pct((n('r2_preco_renovavel') ?? 0) * 100, 0)} da variação.`}>
          <PriceRenewablesChart data={m.precos_drivers} year={year} />
        </ChartCard>

        <ChecksCard title="Os preços coincidem com os publicados pela REN" checks={checks}
          sub="Calculados no Snowflake a partir do preço de cada período de mercado e comparados com o Data Hub" />
      </div>
      <AreaProvenance meta={m.meta} />
    </div>
  );
}

