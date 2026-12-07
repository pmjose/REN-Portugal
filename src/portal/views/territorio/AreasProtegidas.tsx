import { useRntMap, useTerritorio, useTerritorioMap } from '../../data/store';
import { factNum, factStr, num, pct } from '../../data/fmt';
import { ClassesChart, StorksChart, TerritoryMap } from '../../charts/territorio';
import { AREA_COLOUR, NET } from '../../charts/territorio-series';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const CLASS_LABEL: Record<string, string> = { ZEC: 'Zonas especiais de conservação', ZPE: 'Zonas de proteção especial', 'Área protegida': 'Áreas protegidas', Qualquer: 'Em qualquer uma, sem repetir' };

export default function AreasProtegidas() {
  const s = useTerritorio(), base = useRntMap(), over = useTerritorioMap();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas['areas-protegidas'];
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const km = (rede: string, classe: string) => d.km_classificadas.find(k => k.rede === rede && k.classe === classe)?.km ?? 0;
  const classes = ['ZEC', 'ZPE', 'Área protegida', 'Qualquer'].map(c => ({ label: CLASS_LABEL[c], linhas: km('linha', c), gasodutos: km('gasoduto', c) }));
  const storks = [...d.cegonhas].sort((a, b) => a.ano - b.ano);
  const snac = pub('TER_SNAC_HA'), sens = pub('TER_SENS_KM'), def = pub('TER_CEGONHAS_DEFEITOS');
  const c25 = d.cegonhas.find(c => c.ano === 2025);
  const checks = d.verificacao.filter(c => c.pagina === 'Áreas protegidas');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'territorio/areas-protegidas');
  const sources = d.fontes.filter(x => ['RI25', 'OSM', 'DGT'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>As linhas e os gasodutos da REN nas áreas classificadas, segundo a REN e pelos nossos cálculos sobre dados abertos</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Ativos da REN em áreas classificadas" scope="SNAC · Relatório Integrado 2025" value={num(snac?.valor)} unit="ha"
          delta={{ text: `${pct(factNum(f, 'peso_das_areas_classificadas_do_snac_pct'))} dos ${num(factNum(f, 'area_dos_ativos_da_ren_ha'))} ha de faixas de servidão e património`, tone: 'neutral' }}
          note={snac ? <>Sem contar duas vezes as áreas que se sobrepõem <SourceLink url={snac.url} /></> : undefined} />
        <Kpi label="Gasodutos e linhas em áreas sensíveis" scope="2025 · segundo a REN" value={num(sens?.valor, 1)} unit="km"
          delta={{ text: `${num(factNum(f, 'peso_dos_gasodutos_e_linhas_em_areas_sensiveis_pct'))}% do total; ${num(factNum(f, 'gasodutos_e_linhas_em_areas_sensiveis_2024_km'), 1)} km em 2024`, tone: 'neutral' }}
          note={sens ? <>Relatório Integrado 2025 <SourceLink url={sens.url} /></> : undefined} />
        <Kpi label="Linhas em ZEC, ZPE ou áreas protegidas" scope="OpenStreetMap e DGT · cálculo nosso" value={num(factNum(f, 'linhas_em_zec_zpe_ou_areas_protegidas_km_calculado'), 1)} unit="km"
          delta={{ text: `${pct(factNum(f, 'peso_das_linhas_em_areas_classificadas_pct_calculado'))} dos ${num(factNum(f, 'linhas_mapeadas_km_calculado'), 1)} km de traçado mapeados`, tone: 'neutral' }}
          note="Cada troço contado uma vez, mesmo onde as áreas se sobrepõem" />
        <Kpi label="Gasodutos em ZEC, ZPE ou áreas protegidas" scope="OpenStreetMap e DGT · cálculo nosso" value={num(factNum(f, 'gasodutos_em_zec_zpe_ou_areas_protegidas_km_calculado'), 1)} unit="km"
          delta={{ text: `Dos ${num(factNum(f, 'gasodutos_mapeados_km_calculado'), 1)} km de gasodutos de transporte mapeados`, tone: 'neutral' }}
          note="Gasodutos da REN ou de transporte no OpenStreetMap" />
        <Kpi label="Ninhos de cegonha-branca" scope="2025 · nos apoios da REN" value={num(c25?.ninhos)}
          delta={{ text: `Taxa de acidentes de ${num(c25?.taxa, 2)}% (${num(factNum(f, 'taxa_de_acidentes_das_cegonhas_2024_pct'), 2)}% em 2024)`, tone: 'neutral' }}
          note={c25 ? <>Relatório Integrado 2025 <SourceLink url={c25.url} /></> : undefined} />
        <Kpi label="Defeitos causados por cegonhas" scope="2025 face a 2024" value={`−${pct(def?.valor)}`}
          delta={{ text: 'Uma das duas principais causas de defeitos nas linhas', tone: 'neutral' }}
          note={def ? <>Relatório Integrado 2025 <SourceLink url={def.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As áreas classificadas e a rede" sub="ZEC, ZPE e áreas protegidas da DGT, com as linhas e os gasodutos mapeados no OpenStreetMap"
          legend={<Legend items={[...Object.entries(AREA_COLOUR).map(([k, c]) => ({ label: CLASS_LABEL[k], color: c })), { label: 'Linhas', color: NET.linha }, { label: 'Gasodutos', color: NET.gasoduto }]} />}
          foot={over.status === 'ready' ? <>DGT (CC BY 4.0) e © OpenStreetMap (ODbL), lidos a {over.data.obtido_em.split('-').reverse().join('/')} <SourceLink url={over.data.fontes[0].url} /></> : undefined}>
          {base.status === 'ready' && over.status === 'ready'
            ? <TerritoryMap base={base.data} over={over.data} mode={{ kind: 'areas' }} label="Mapa das áreas classificadas e da rede de transporte em Portugal continental" />
            : <ViewLoading state={base.status !== 'ready' ? base : over} />}
        </ChartCard>

        <ChartCard title="A rede em cada tipo de área classificada" ask="classificadas" sub="km de linhas e de gasodutos dentro de cada tipo de área (cálculo nosso); as áreas sobrepõem-se, por isso a última barra conta cada troço uma vez"
          legend={<Legend items={[{ label: 'Linhas', color: NET.linha }, { label: 'Gasodutos', color: NET.gasoduto }]} />}
          foot={<>A REN publica outra medida: {num(sens?.valor, 1)} km em áreas sensíveis. Cálculo nosso sobre o OpenStreetMap e a DGT</>}>
          <ClassesChart data={classes} />
        </ChartCard>

        <ChartCard title="As áreas classificadas com mais rede" sub={`km dentro de cada área (cálculo nosso); a área com mais linhas é ${factStr(f, 'area_classificada_com_mais_linhas_texto')}`}>
          <div className="v-table-wrap">
            <table className="v-table v-ter-areas">
              <thead><tr><th>Área</th><th>Tipo</th><th>Linhas (km)</th><th>Gasodutos (km)</th></tr></thead>
              <tbody>
                {d.km_por_area.map(a => (
                  <tr key={a.classe + a.area}><td>{a.area}</td><td>{a.classe}</td><td>{num(a.km_linhas, 1)}</td><td>{num(a.km_gasodutos, 1)}</td></tr>
                ))}
              </tbody>
            </table>
          </div>
        </ChartCard>

        <ChartCard title="A proteção da cegonha-branca" ask="cegonhas" sub="Intervenções da REN nos apoios das linhas em cada ano"
          legend={<Legend items={[{ label: 'Plataformas instaladas', color: C.prev }, { label: 'Dissuasores de poiso', color: C.eolica }, { label: 'Ninhos transferidos', color: C.carrico }]} />}
          foot={<>Os ninhos e a taxa de acidentes de cada ano estão em cada barra. Relatório Integrado 2025 <SourceLink url={c25?.url ?? ''} /></>}>
          <StorksChart data={storks} />
        </ChartCard>

        <ChecksCard title="Os dados abertos face aos números da REN" checks={checks}
          sub="Os km de gasodutos e de linhas mapeados no OpenStreetMap face aos que a REN publica" />
        <DiscrepancyCard title="Duas formas de medir a rede nas áreas classificadas" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
