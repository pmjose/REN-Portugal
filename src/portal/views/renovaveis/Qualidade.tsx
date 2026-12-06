import { useGasesRenovaveis } from '../../data/store';
import { dia, factNum, factStr, num } from '../../data/fmt';
import { PcsDailyChart, PointRangeChart } from '../../charts/gases';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

export default function Qualidade() {
  const s = useGasesRenovaveis();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const g = s.data;
  const page = g.paginas.qualidade;
  const f = page.factos;
  const pub = (id: string) => g.factos_publicados.find(x => x.id === id);
  const day = g.pcs_dias[g.pcs_dias.length - 1];
  const wl = g.limites.find(l => l.caracteristica === 'Índice de Wobbe');
  const dl = g.limites.find(l => l.caracteristica === 'Densidade relativa');
  const wobbe = g.qualidade.map(p => ({ ponto: p.ponto, min: p.wobbe_min, max: p.wobbe_max }));
  const pcs = g.qualidade.map(p => ({ ponto: p.ponto, min: p.pcs_min, max: p.pcs_max, mediana: p.pcs_mediana }));
  const ok = pub('QUAL_CUMPRIMENTO'), five = pub('QUAL_CINCO_LIMITES');
  const checks = g.verificacao.filter(c => c.pagina === 'Qualidade do gás');
  const sources = g.fontes.filter(x => ['QSG25', 'RQS26', 'ENTSOG'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={g.meta}>A qualidade do gás na rede de transporte em 2025 (ERSE) e o poder calorífico de cada dia até {dia(day?.d ?? g.meta.dia)} (ENTSOG)</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Limites cumpridos em 2025" scope="Dez pontos monitorizados · ERSE" value="todos"
          delta={{ text: 'Índice de Wobbe, densidade, água, sulfureto de hidrogénio e enxofre total', tone: 'neutral' }}
          note={ok ? <>«foram respeitados todos os limites estabelecidos no RQS» <SourceLink url={ok.url} /></> : undefined} />
        <Kpi label="Índice de Wobbe registado" scope="2025 · mínimo e máximo dos dez pontos" value={`${num(factNum(f, 'wobbe_minimo_registado_2025_mj_m3'), 2)} a ${num(factNum(f, 'wobbe_maximo_registado_2025_mj_m3'), 2)}`} unit="MJ/m3(n)"
          delta={{ text: `Limites: ${num(wl?.minimo, 2)} a ${num(wl?.maximo, 2)} MJ/m3(n)`, tone: 'neutral' }} />
        <Kpi label="Poder calorífico superior" scope="2025 · mínimo e máximo dos dez pontos" value={`${num(factNum(f, 'pcs_minimo_registado_2025_kwh_m3'), 2)} a ${num(factNum(f, 'pcs_maximo_registado_2025_kwh_m3'), 2)}`} unit="kWh/m3(n)"
          delta={{ text: `Mais alto em ${factStr(f, 'ponto_com_pcs_mais_alto')}`, tone: 'neutral' }}
          note={five ? <>Sem limite regulamentar: só cinco características têm limites <SourceLink url={five.url} /></> : undefined} />
        <Kpi label="Metano na rede de transporte" scope="2025 · ERSE" value={`${num(factNum(f, 'metano_minimo_na_rede_de_transporte_pct'), 2)} a ${num(factNum(f, 'metano_maximo_na_rede_de_transporte_pct'), 2)}`} unit="% mol"
          delta={{ text: `No terminal de GNL: ${num(pub('QUAL_METANO_GNL_MIN')?.valor, 2)} a ${num(pub('QUAL_METANO_GNL_MAX')?.valor, 2)}% mol`, tone: 'neutral' }}
          note={pub('QUAL_METANO_RNTG_MIN') ? <>Percentagem molar <SourceLink url={pub('QUAL_METANO_RNTG_MIN')?.url ?? ''} /></> : undefined} />
        <Kpi label="Poder calorífico em Sines" scope="Últimos 365 dias · ENTSOG" value={`${num(factNum(f, 'pcs_sines_365_dias_minimo_kwh_m3'), 2)} a ${num(factNum(f, 'pcs_sines_365_dias_maximo_kwh_m3'), 2)}`} unit="kWh/m3(n)"
          delta={{ text: `Média de ${num(factNum(f, 'pcs_sines_365_dias_medio_kwh_m3_calculado'), 2)} (cálculo nosso), em ${num(factNum(f, 'dias_com_pcs_em_sines_n'))} dias`, tone: 'neutral' }}
          note="O gás que o terminal de GNL envia para a rede, dia a dia" />
        <Kpi label="Densidade relativa com hidrogénio" scope="Regulamento da Qualidade de Serviço" value={num(pub('QUAL_DENS_H2')?.valor, 4)} unit="mínimo"
          delta={{ text: `Para misturas até 20% de hidrogénio em volume; sem hidrogénio, ${num(dl?.minimo, 4)}`, tone: 'neutral' }}
          note={pub('QUAL_DENS_H2') ? <>Hidrogénio injetado com pureza mínima de {num(pub('QUAL_H2_PUREZA')?.valor)}% mol <SourceLink url={pub('QUAL_DENS_H2')?.url ?? ''} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="O índice de Wobbe em cada ponto da rede de transporte" ask="wobbe" sub="Mínimo e máximo de 2025, MJ/m3(n), dentro dos limites regulamentares"
          foot={<>A ERSE monitoriza as características do gás para o correto funcionamento das infraestruturas e equipamentos e a segurança na sua utilização. ERSE, Quadro B-4 <SourceLink url={`${g.fontes.find(x => x.id === 'QSG25')?.url ?? ''}#page=98`} /></>}>
          <PointRangeChart data={wobbe} unit="MJ/m3(n)" limits={{ min: wl?.minimo, max: wl?.maximo }} color={C.carrico} />
        </ChartCard>

        <ChartCard wide title="O poder calorífico superior em cada ponto" sub="Mínimo, mediana e máximo de 2025, kWh/m3(n)"
          foot={<>Segundo a ERSE, o poder calorífico é usado na conversão dos volumes medidos nos contadores em energia fornecida, para faturar. ERSE, Quadro B-3 <SourceLink url={`${g.fontes.find(x => x.id === 'QSG25')?.url ?? ''}#page=97`} /></>}>
          <PointRangeChart data={pcs} unit="kWh/m3(n)" color={C.gas} />
        </ChartCard>

        <ChartCard wide title="O poder calorífico de cada dia nos pontos de entrada" ask="pcs-diario" sub={`Últimos 365 dias até ${dia(day?.d ?? g.meta.dia)}, kWh/m3(n) · ENTSOG`}
          legend={<Legend items={[{ label: 'Sines (terminal de GNL)', color: C.gnl }, { label: 'VIP Ibérico, entrada', color: C.media }, { label: 'Carriço, extração', color: C.carrico }]} />}
          foot={`A ENTSOG publica o valor de um ponto nos dias em que há gás a entrar por ele: nos últimos 365 dias, ${num(g.pcs_dias.filter(x => x.espanha != null).length)} dias no VIP Ibérico e ${num(g.pcs_dias.filter(x => x.carrico != null).length)} no Carriço.`}>
          <PcsDailyChart data={g.pcs_dias} />
        </ChartCard>

        <ChecksCard title="O poder calorífico da ENTSOG coincide com a ERSE" checks={checks}
          sub="O mínimo e o máximo de 2025 em Sines na ENTSOG, comparados com o quadro da ERSE, e os dez pontos face aos limites do índice de Wobbe" />
      </div>
      <AreaProvenance meta={g.meta} sources={sources} />
    </div>
  );
}
