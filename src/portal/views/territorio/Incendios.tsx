import { useState } from 'react';
import { useRntMap, useTerritorio, useTerritorioMap } from '../../data/store';
import { factNum, num } from '../../data/fmt';
import { BurntYearsChart, TerritoryMap } from '../../charts/territorio';
import { NET } from '../../charts/territorio-series';
import { BarsChart } from '../../charts/distribuicao';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

export default function Incendios() {
  const s = useTerritorio(), base = useRntMap(), over = useTerritorioMap();
  const [ano, setAno] = useState(2017);
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.incendios;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const lei = pub('TER_LEI_LINHAS'), leiGas = pub('TER_LEI_GAS'), cam = pub('TER_CAMARAS'), veg = pub('ATV_VEG_RESP');
  const worst = factNum(f, 'ano_com_mais_linhas_em_area_ardida_ano');
  const strips = d.faixas.map(x => ({ label: x.rede === 'linha' ? `Linhas, ${num(x.largura_m)} m de largura` : `Gasodutos, ${num(x.largura_m)} m de largura`,
    valor: x.ha, color: x.rede === 'linha' ? NET.linha : NET.gasoduto, nota: `${num(x.km, 1)} km mapeados` }));
  const years = over.status === 'ready' ? over.data.ardidas.map(a => a.ano) : [];
  const checks = d.verificacao.filter(c => c.pagina === 'Incêndios rurais');
  const sources = d.fontes.filter(x => ['DL82', 'ICNF', 'OSM', 'RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>As faixas de gestão de combustível que a lei exige e a rede da REN dentro das áreas ardidas de cada ano, desde 2009</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Faixa mínima junto às linhas" scope="Decreto-Lei n.º 82/2021, artigo 49.º" value={num(lei?.valor)} unit="m"
          delta={{ text: 'Para cada lado dos condutores exteriores', tone: 'neutral' }}
          note={lei ? <>Linhas de muito alta e de alta tensão <SourceLink url={lei.url} /></> : undefined} />
        <Kpi label="Faixa mínima junto aos gasodutos" scope="Decreto-Lei n.º 82/2021, artigo 49.º" value={num(leiGas?.valor)} unit="m"
          delta={{ text: 'Para cada lado do eixo da conduta', tone: 'neutral' }}
          note={leiGas ? <>Rede de transporte de gás <SourceLink url={leiGas.url} /></> : undefined} />
        <Kpi label="Área mínima das faixas" scope="A partir do eixo · cálculo nosso" value={num(factNum(f, 'faixas_minimas_no_total_ha_calculado'))} unit="ha"
          delta={{ text: `A REN gere a vegetação de mais de ${num(veg?.valor, 1)} mil ha`, tone: 'neutral' }}
          note="Sem a largura entre os condutores nem as linhas que partilham o corredor" />
        <Kpi label="Linhas em área ardida no pior ano" scope={`${worst} · cálculo nosso`} value={num(factNum(f, 'linhas_em_area_ardida_nesse_ano_km_calculado'), 1)} unit="km"
          delta={{ text: `E ${num(factNum(f, 'gasodutos_em_area_ardida_nesse_ano_km_calculado'), 1)} km de gasodutos, em ${num(factNum(f, 'area_ardida_nesse_ano_segundo_o_icnf_ha'))} ha ardidos`, tone: 'neutral' }}
          note="Rede dentro das áreas ardidas do ICNF; não são km danificados" />
        <Kpi label="Linhas em área ardida em 2025" scope="2025 · cálculo nosso" value={num(factNum(f, 'linhas_em_area_ardida_2025_km_calculado'), 1)} unit="km"
          delta={{ text: `E ${num(factNum(f, 'gasodutos_em_area_ardida_2025_km_calculado'), 1)} km de gasodutos, em ${num(factNum(f, 'area_ardida_2025_segundo_o_icnf_ha'))} ha ardidos`, tone: 'neutral' }}
          note="Áreas ardidas do ICNF no continente" />
        <Kpi label="Câmaras de vigilância de incêndios" scope="Em torres de muito alta tensão" value={`mais de ${num(cam?.valor)}`}
          delta={{ text: 'Cobrem mais de um milhão de hectares', tone: 'neutral' }}
          note={cam ? <>Relatório Integrado 2025 <SourceLink url={cam.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As áreas ardidas e a rede" sub={`Áreas ardidas de ${ano} (ICNF), com as linhas e os gasodutos mapeados no OpenStreetMap`}
          legend={<Legend items={[{ label: 'Área ardida', color: NET.ardida }, { label: 'Linhas', color: NET.linha }, { label: 'Gasodutos', color: NET.gasoduto }]} />}
          foot={<>ICNF e © OpenStreetMap (ODbL) <SourceLink url={d.fontes.find(x => x.id === 'ICNF')?.url ?? ''} /></>}>
          <div className="v-map-toggles" role="group" aria-label="Ano das áreas ardidas">
            {years.map(y => <button key={y} type="button" aria-pressed={ano === y} onClick={() => setAno(y)}>{y}</button>)}
          </div>
          {base.status === 'ready' && over.status === 'ready'
            ? <TerritoryMap base={base.data} over={over.data} mode={{ kind: 'ardidas', ano }} label={`Mapa das áreas ardidas de ${ano} e da rede de transporte`} />
            : <ViewLoading state={base.status !== 'ready' ? base : over} />}
        </ChartCard>

        <ChartCard title="A rede dentro das áreas ardidas, ano a ano" ask="ardidas-anos" sub="km de linhas e de gasodutos dentro das áreas ardidas de cada ano, de 2009 a 2025 (cálculo nosso)"
          legend={<Legend items={[{ label: 'Linhas', color: NET.linha }, { label: 'Gasodutos', color: NET.gasoduto }]} />}
          foot="A área ardida de cada ano é a do ICNF; a rede é a mapeada hoje no OpenStreetMap, por isso os primeiros anos podem incluir troços que ainda não existiam.">
          <BurntYearsChart data={d.ardidas} />
        </ChartCard>

        <ChartCard title="As faixas mínimas que a lei exige" ask="faixas" sub="Hectares de faixa de gestão de combustível, medidos a partir do eixo (cálculo nosso)"
          foot={<>A REN gere a vegetação de mais de {num(veg?.valor, 1)} mil ha, com a largura real entre os condutores e as zonas florestais <SourceLink url={veg?.url ?? ''} /></>}>
          <BarsChart data={strips} unit="ha" />
        </ChartCard>

        <ChecksCard title="As geometrias coincidem com o ICNF" checks={checks}
          sub="A área das geometrias ardidas de cada ano face à área que o ICNF publica para cada uma" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
