import { useRntMap, useTerritorio, useTerritorioMap } from '../../data/store';
import { factNum, factStr, num } from '../../data/fmt';
import { ClimateYearsChart, GustsChart, TerritoryMap } from '../../charts/territorio';
import { GUSTS } from '../../charts/territorio-series';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

export default function Clima() {
  const s = useTerritorio(), base = useRntMap(), over = useTerritorioMap();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.clima;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const km = pub('KRI_KM'), postes = pub('KRI_POSTES'), rec = pub('KRI_CABOS'), pasec = pub('TER_PASEC');
  const top = d.kristin.filter(k => k.r28 != null).slice(0, 15).map(k => ({ nome: k.nome, r28: k.r28!, r27: k.r27 }));
  const unnamed = top.some(t => /\(OSM \d+\)$/.test(t.nome));
  const last = Math.max(...d.clima_anos.map(y => y.ano));
  const years = d.clima_anos.map(y => ({ label: y.ano === last ? `${y.ano}*` : String(y.ano), ano: y.ano, rajadas: y.dias_rajada_100, calor: y.dias_40c,
    rajada_max: y.rajada_max, tmax: y.tmax_max, parcial: y.ano === last }));
  const checks = d.verificacao.filter(c => c.pagina === 'Tempestades e clima');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'territorio/clima');
  const sources = d.fontes.filter(x => ['KRI1', 'KRI2', 'PASEC', 'OPENMETEO', 'OSM'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A depressão Kristin como a REN a publicou, e as rajadas e o calor nas subestações da RNT desde 2016</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Linhas fora de operação pela Kristin" scope="Janeiro de 2026 · segundo a REN" value={num(km?.valor)} unit="km"
          delta={{ text: `${num(factNum(f, 'parte_da_rede_de_transporte_fora_de_operacao_pct'))}% da rede de transporte, em ${num(factNum(f, 'linhas_afetadas_n'))} linhas`, tone: 'neutral' }}
          note={km ? <>Comunicado da REN, 29 de janeiro de 2026 <SourceLink url={km.url} /></> : undefined} />
        <Kpi label="Postes derrubados pela Kristin" scope="Segundo a REN, a 29 de janeiro" value={num(postes?.valor)}
          delta={{ text: `${num(factNum(f, 'postes_derrubados_ou_seriamente_danificados_segundo_a_ren_a_10_de_fevereiro_n'))} entre derrubados e seriamente danificados, a 10 de fevereiro`, tone: 'neutral' }}
          note={postes ? <>No maior evento anterior, em 2009, foram {num(factNum(f, 'apoios_perdidos_em_2009_o_maior_evento_anterior_n'))} apoios <SourceLink url={postes.url} /></> : undefined} />
        <Kpi label="Rajada máxima a 28 de janeiro" scope={`${factStr(f, 'subestacao_com_a_maior_rajada_texto')} · cálculo nosso`} value={num(factNum(f, 'rajada_maxima_a_28_de_janeiro_de_2026_kmh_calculado'))} unit="km/h"
          delta={{ text: `${num(factNum(f, 'subestacoes_com_rajada_de_100_kmh_ou_mais_a_28_de_janeiro_n_calculado'))} de ${num(factNum(f, 'subestacoes_com_dados_n'))} subestações com 100 km/h ou mais`, tone: 'neutral' }}
          note="Reanálise do Open-Meteo em cada subestação, não medições da REN" />
        <Kpi label="Recuperação a 10 de fevereiro" scope="Cabos danificados já desmontados" value={num(rec?.valor)} unit="%"
          delta={{ text: `${num(factNum(f, 'infraestruturas_danificadas_ja_desmontadas_a_10_de_fevereiro_pct'))}% das infraestruturas; ${num(factNum(f, 'trabalhadores_na_recuperacao_n'))} trabalhadores no terreno`, tone: 'neutral' }}
          note={rec ? <>Comunicado da REN, 10 de fevereiro de 2026 <SourceLink url={rec.url} /></> : undefined} />
        <Kpi label="Rajada máxima de 2016 a 2025" scope={`${factStr(f, 'dia_da_rajada_maxima_desde_2016_texto')} · cálculo nosso`} value={num(factNum(f, 'rajada_maxima_desde_2016_kmh_calculado'))} unit="km/h"
          delta={{ text: `${factNum(f, 'ano_com_mais_dias_de_rajada_de_100_kmh_ou_mais_ano')} foi o ano com mais dias de rajadas de 100 km/h ou mais: ${num(factNum(f, 'dias_nesse_ano_n_calculado'))}`, tone: 'neutral' }}
          note="Em pelo menos uma subestação da RNT" />
        <Kpi label="Dias com 40 °C ou mais em 2025" scope="Em pelo menos uma subestação · cálculo nosso" value={num(factNum(f, 'dias_de_40_c_ou_mais_em_2025_n_calculado'))}
          delta={{ text: `O máximo desde 2016 foi em ${factNum(f, 'ano_com_mais_dias_de_40_c_ou_mais_ano')}, com ${num(factNum(f, 'dias_de_40_c_nesse_ano_n_calculado'))} dias`, tone: 'neutral' }}
          note="Temperatura máxima diária da reanálise do Open-Meteo" />
      </div>

      <div className="v-grid">
        <ChartCard title="As rajadas nas subestações a 28 de janeiro de 2026" sub="Rajada máxima do dia em cada subestação da RNT (Open-Meteo, cálculo nosso), sobre as linhas"
          legend={<Legend items={GUSTS.map(g => ({ label: g.label, color: g.color }))} />}
          foot={<>Reanálise do Open-Meteo (CC BY 4.0) nas subestações do OpenStreetMap <SourceLink url={d.fontes.find(x => x.id === 'OPENMETEO')?.url ?? ''} /></>}>
          {base.status === 'ready' && over.status === 'ready'
            ? <TerritoryMap base={base.data} over={over.data} mode={{ kind: 'rajadas', pontos: d.kristin }} label="Mapa das rajadas máximas nas subestações a 28 de janeiro de 2026" />
            : <ViewLoading state={base.status !== 'ready' ? base : over} />}
        </ChartCard>

        <ChartCard title="As subestações com as rajadas mais fortes" ask="kristin" sub="As quinze rajadas máximas de 28 de janeiro de 2026, km/h (cálculo nosso)"
          foot={`A REN não publica o vento nas suas instalações; estes valores são de um modelo meteorológico, não de anemómetros.${unnamed ? ' Os postos sem nome no OpenStreetMap aparecem com o seu número OSM.' : ''}`}>
          <GustsChart data={top} />
        </ChartCard>

        <ChartCard title="Dias de rajadas fortes e de calor, ano a ano" ask="clima-anos" sub="Dias com rajada de 100 km/h ou mais, e com 40 °C ou mais, em pelo menos uma subestação (cálculo nosso)"
          legend={<Legend items={[{ label: 'Rajada de 100 km/h ou mais', color: C.hidrica }, { label: '40 °C ou mais', color: C.alerta }]} />}
          foot={`* ${last}: de janeiro a novembro. Reanálise do Open-Meteo nas ${num(factNum(f, 'subestacoes_com_dados_n'))} subestações da RNT mapeadas no OpenStreetMap.`}>
          <ClimateYearsChart data={years} />
        </ChartCard>

        <ChartCard title="O que a REN publica sobre o clima" sub="Planos de emergência e adaptação às alterações climáticas">
          <ul className="v-rules">
            {pasec && <li><b>Plano de emergência.</b> A REN ativou o PASEC a 10 de novembro de 2026, para as tempestades Bruna e Charles <SourceLink url={pasec.url} /></li>}
            <li><b>Kristin.</b> A Subestação do Zêzere ficou parcialmente destruída; no gás, os estragos foram nas instalações de superfície do Carriço, sem consequência para o abastecimento <SourceLink url={km?.url ?? ''} /></li>
            <li><b>Adaptação.</b> A REN não publica o investimento em adaptação às alterações climáticas.</li>
          </ul>
        </ChartCard>

        <ChecksCard title="As subestações do mapa e do clima" checks={checks}
          sub="As subestações com dados do Open-Meteo face às subestações da REN mapeadas no OpenStreetMap" />
        <DiscrepancyCard title="A depressão Kristin, nos comunicados da REN" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
