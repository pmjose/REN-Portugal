import { useSustentabilidade } from '../../data/store';
import { factNum, num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { COMPANY, TARGET } from '../../charts/empresa-series';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

const COMPANIES = Object.entries(COMPANY).map(([key, color]) => ({ key, label: key, color }));
const BASE = [{ key: 'base', label: '2023, o ano base', color: TARGET.base }, { key: 'v2025', label: '2025', color: TARGET.atual }];

export default function Metano() {
  const s = useSustentabilidade();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.metano;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const ch4 = pub('SUS_CH4_2025'), portgas = pub('SUS_CH4_PORTGAS_2025'), sf6 = pub('SUS_SF6_2025'), fuga = pub('SUS_SF6_FUGA_2025'), ogmp = pub('SUS_OGMP_NIVEL'), st = pub('SUS_LDAR_ESTACOES');
  const byCompany = [2023, 2024, 2025].map(ano => ({ label: String(ano), ...Object.fromEntries(d.metano.filter(m => m.ano === ano).map(m => [m.empresa, m.tco2])) }));
  const sf6Years = d.sf6.map(x => ({ label: String(x.ano), tco2: x.tco2 }));
  const bases = d.metas.filter(m => !m.compromisso.startsWith('Âmbito')).map(m => ({ label: m.compromisso, base: m.base, v2025: m.valor_2025 }));
  const share = ch4?.valor && portgas?.valor ? Math.round((100 * portgas.valor) / ch4.valor) : null;
  const checks = d.verificacao.filter(c => c.pagina === 'Metano e SF6');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'sustentabilidade/metano');
  const sources = d.fontes.filter(x => ['RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>O metano das infraestruturas de gás, por empresa, e o SF6 dos equipamentos elétricos, de 2023 a 2025</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Emissões de metano" scope="2025 · infraestruturas de gás" value={num(ch4?.valor)} unit="tCO2eq"
          delta={{ text: `Menos ${pct(factNum(f, 'reducao_do_metano_face_a_2024_pct'), 0)} do que em 2024; ${pct(factNum(f, 'metano_em_2025_acima_do_ano_base_de_2023_pct'), 0)} acima de 2023, o ano base`, tone: 'neutral' }}
          note={ch4 ? <>Compromisso: {pct(pub('SUS_META_CH4_PCT')?.valor, 0)} até 2030, face a 2023 <SourceLink url={ch4.url} /></> : undefined} />
        <Kpi label="Metano da REN Portgás" scope="2025 · distribuição de gás" value={num(portgas?.valor)} unit="tCO2eq"
          delta={{ text: `${pct(share, 0)} do metano do Grupo (cálculo nosso)`, tone: 'neutral' }}
          note={portgas ? <>Sobretudo emissões fugitivas, segundo o quadro por empresa <SourceLink url={portgas.url} /></> : undefined} />
        <Kpi label="Emissões de SF6" scope="2025 · equipamentos elétricos" value={num(sf6?.valor)} unit="tCO2eq"
          delta={{ text: `Mais ${pct(factNum(f, 'aumento_do_sf6_face_a_2024_pct'), 0)} do que em 2024; menos ${pct(Math.abs(factNum(f, 'sf6_em_2025_face_a_2023_pct') ?? 0), 0)} do que em 2023`, tone: 'neutral' }}
          note={sf6 ? <>Mais {pct(factNum(f, 'aumento_do_sf6_na_rnt_pct'), 0)} na RNT e menos {pct(factNum(f, 'reducao_do_sf6_na_transemel_pct'), 0)} na Transemel, segundo a REN <SourceLink url={pub('SUS_SF6_VAR')?.url ?? sf6.url} /></> : undefined} />
        <Kpi label="Taxa de fuga de SF6" scope="2025 · da massa instalada" value={pct(fuga?.valor, 3)}
          delta={{ text: `${pct(pub('SUS_SF6_FUGA_2024')?.valor, 3)} em 2024 e ${pct(factNum(f, 'taxa_de_fuga_de_sf6_2023_pct'), 2)} em 2023`, tone: 'neutral' }}
          note={fuga ? <>{num(factNum(f, 'massa_de_sf6_instalada_2025_ton'), 1)} toneladas de SF6 instaladas <SourceLink url={fuga.url} /></> : undefined} />
        <Kpi label="Nível de relato OGMP 2.0" scope="2025 · média, num máximo de 5" value={num(ogmp?.valor, 1)}
          delta={{ text: 'Gold Standard Reporting da OGMP pelo quinto ano consecutivo', tone: 'neutral' }}
          note={ogmp ? <>Só {pct(factNum(f, 'empresas_com_o_gold_standard_reporting_pct'), 0)} das empresas atingiram este nível <SourceLink url={ogmp.url} /></> : undefined} />
        <Kpi label="Estações monitorizadas" scope="2025 · rede de transporte de gás" value={num(st?.valor)}
          delta={{ text: 'Além de duas campanhas de deteção e reparação de fugas', tone: 'neutral' }}
          note={st ? <>Com o terminal de GNL e o armazenamento subterrâneo <SourceLink url={st.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="O metano por empresa, 2023 a 2025" ask="metano-empresas" sub="tCO2eq das perdas nas infraestruturas de gás de cada empresa do Grupo"
          legend={<Legend items={COMPANIES.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Relatório Integrado 2025, emissões de metano na rede de gás <SourceLink url={d.metano[0]?.url ?? ''} /></>}>
          <GroupedChart data={byCompany} series={COMPANIES} unit="tCO2eq" digits={0} />
        </ChartCard>

        <ChartCard title="O SF6, 2023 a 2025" ask="sf6-emissoes" sub="tCO2eq de SF6, o gás isolante dos equipamentos de alta e muito alta tensão"
          foot={<>Compromisso: {pct(pub('SUS_META_SF6_PCT')?.valor, 0)} até 2030, face a 2023. Relatório Integrado 2025 <SourceLink url={d.sf6[0]?.url ?? ''} /></>}>
          <GroupedChart data={sf6Years} series={[{ key: 'tco2', label: 'SF6', color: C.importacao }]} unit="tCO2eq" digits={0} height={220} />
        </ChartCard>

        <ChartCard title="O metano e o SF6 face a 2023" sub="tCO2eq em 2023, o ano base dos dois compromissos, e em 2025"
          legend={<Legend items={BASE.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Relatório Integrado 2025, compromissos de redução de emissões <SourceLink url={d.metas[0]?.url ?? ''} /></>}>
          <GroupedChart data={bases} series={BASE} unit="tCO2eq" digits={0} height={220} />
        </ChartCard>

        <ChecksCard title="As empresas somam o metano publicado" checks={checks}
          sub="O metano das quatro empresas face ao total de cada ano, e as variações do metano e do SF6 recalculadas" />
        <DiscrepancyCard title="A meta do metano, no relatório" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
