import { useAtivos } from '../../data/store';
import { factNum, factStr, num } from '../../data/fmt';
import { CountsChart, DecadesChart, ProgramsChart, type DecadeRow, type ProgramRow } from '../../charts/ativos';
import { INFRAS, VOLTAGES } from '../../charts/ativos-series';
import { BarsChart } from '../../charts/distribuicao';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

// The primary voltage of a transformer (400/60 is 400); the user-operated 230/31,5 kV units go apart.
const primary = (t: string) => {
  const p = t.split('/')[0];
  return ['400', '220', '150'].includes(p) ? p : 'outra';
};
const GROUP_LABEL: Record<string, string> = {
  'Substituição de equipamentos elétricos e eletrónicos': 'Substituição de equipamentos elétricos e eletrónicos',
  'Intervenção em equipamentos e sistemas auxiliares': 'Equipamentos e sistemas auxiliares',
  'Proteção anticorrosiva': 'Proteção anticorrosiva',
};

export default function Idade() {
  const s = useAtivos();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.idade;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const decades: DecadeRow[] = [];
  for (let y = 1960; y <= 2020; y += 10) {
    const row = { decada: y, label: String(y) } as DecadeRow;
    for (const t of d.transformadores.filter(x => Math.floor(x.fabrico / 10) * 10 === y)) row[primary(t.tensoes)] = (row[primary(t.tensoes)] ?? 0) + 1;
    decades.push(row);
  }
  const subDecades = [];
  for (let y = 1950; y <= 2020; y += 10) subDecades.push({ label: String(y), n: d.subestacoes.filter(x => Math.floor(x.ano / 10) * 10 === y).length,
    nota: d.subestacoes.filter(x => Math.floor(x.ano / 10) * 10 === y).map(x => x.nome).slice(0, 6).join(', ') + (d.subestacoes.filter(x => Math.floor(x.ano / 10) * 10 === y).length > 6 ? '…' : '') });
  const groups: ProgramRow[] = Object.keys(GROUP_LABEL).map(g => {
    const row: ProgramRow = { label: GROUP_LABEL[g] };
    for (const p of d.programas.filter(x => x.programa === g)) row[p.instalacao] = (row[p.instalacao] ?? 0) + p.keur_ano;
    return row;
  });
  const infraColour = Object.fromEntries(INFRAS.map(i => [i.key, i.color]));
  const interventions = d.intervencoes.map(i => ({ label: i.intervencao.replace(/^Intervenção (no|na|nos|nas) /, (_, a: string) => `${a[0].toUpperCase()}${a.slice(1)} `), valor: i.capex, color: infraColour[i.instalacao], nota: i.estado }));
  const oldest = [...d.transformadores].sort((a, b) => a.fabrico - b.fabrico || a.servico - b.servico).slice(0, 10);
  const remSub = pub('CAPEX_REMOD_SUB'), gas = pub('ATV_GAS_25ANOS'), elec = pub('ATV_FIM_VIDA_ELEC');
  const anexoD = d.transformadores[0]?.url ?? '';
  const progUrl = d.programas[0]?.url ?? '';
  const checks = d.verificacao.filter(c => c.pagina === 'Idade e renovação');
  const discrepancies = d.discrepancias.filter(x => x.pagina === 'ativos/idade');
  const sources = d.fontes.filter(x => ['CAR25', 'EQ25', 'RI25', 'PDIRG'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A idade dos transformadores e das subestações da RNT no fim de 2025, a da rede de gás e a renovação proposta</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Transformadores de potência da RNT" scope="Fim de 2025 · Caracterização da RNT" value={num(factNum(f, 'transformadores_de_potencia_n'))}
          delta={{ text: `Idade mediana de ${num(factNum(f, 'idade_mediana_dos_transformadores_no_fim_de_2025_anos_calculado'))} anos (cálculo nosso)`, tone: 'neutral' }}
          note={<>A ERSE conta os mesmos em cada trimestre de 2025 <SourceLink url={anexoD} /></>} />
        <Kpi label="Transformadores fabricados até 1985" scope="Com 40 anos ou mais · cálculo nosso" value={num(factNum(f, 'transformadores_fabricados_ate_1985_n_calculado'))}
          delta={{ text: `O mais antigo: ${factStr(f, 'transformador_mais_antigo_texto')}, de ${factNum(f, 'fabrico_do_transformador_mais_antigo_ano')}`, tone: 'neutral' }}
          note={<>Ano de fabrico de cada unidade, Anexo D <SourceLink url={anexoD} /></>} />
        <Kpi label="Subestações em serviço antes de 1980" scope={`De ${num(factNum(f, 'subestacoes_n'))} subestações da RNT`} value={num(factNum(f, 'subestacoes_em_servico_antes_de_1980_n'))}
          delta={{ text: `As mais antigas desde ${factNum(f, 'entrada_em_servico_das_subestacoes_mais_antigas_ano')}; ${num(factNum(f, 'subestacoes_em_servico_desde_2000_n'))} desde 2000`, tone: 'neutral' }}
          note="Ano de entrada em serviço da instalação, Caracterização da RNT, Anexo A" />
        <Kpi label="Rede de transporte de gás" scope="Ano em que a maior parte entrou em serviço" value={String(factNum(f, 'rede_de_transporte_de_gas_em_servico_na_maior_parte_desde'))}
          delta={{ text: `${num(factNum(f, 'infraestrutura_de_transporte_de_gas_com_mais_de_25_anos_no_fim_de_2024_pct'))}% da infraestrutura com mais de 25 anos no fim de 2024`, tone: 'neutral' }}
          note={gas ? <>Proposta de PDIRG 2026-2035 <SourceLink url={gas.url} /></> : undefined} />
        <Kpi label="Remodelação na eletricidade" scope="2025 · investimento realizado" value={num(remSub?.valor, 1)} unit="M€"
          delta={{ text: `Em subestações, e ${num(factNum(f, 'remodelacao_de_linhas_2025_milhoes_eur'), 1)} M€ em linhas`, tone: 'neutral' }}
          note={elec ? <>Com a remodelação da linha Paraimo – Pereiros 1 e das subestações de Ferreira do Alentejo, Recarei e Alqueva <SourceLink url={elec.url} /></> : undefined} />
        <Kpi label="Programas de fim de vida útil propostos" scope="PDIRG 2026-2035 · proposta" value={num(factNum(f, 'programas_de_fim_de_vida_util_propostos_no_pdirg_n'))}
          delta={{ text: `${num(factNum(f, 'programas_novos_n'))} novos; ${num(factNum(f, 'investimento_anual_dos_programas_mil_eur_calculado'))} mil € por ano (cálculo nosso)`, tone: 'neutral' }}
          note={<>{num(factNum(f, 'programas_com_a_regra_ie_igual_ou_inferior_a_5_n'))} usam a regra IE≤5, do Indicador do Estado do Ativo <SourceLink url={progUrl} /></>} />
      </div>

      <div className="v-grid">
        <ChartCard title="Os transformadores por década de fabrico" ask="trf-decadas" sub="Transformadores de potência da RNT no fim de 2025, pela tensão primária (contagem nossa do Anexo D)"
          legend={<Legend items={VOLTAGES.map(v => ({ label: v.label, color: v.color }))} />}
          foot={<>Anos de fabrico da Caracterização da RNT de 31 de dezembro de 2025, Anexo D <SourceLink url={anexoD} /></>}>
          <DecadesChart data={decades} unit="Transformadores" />
        </ChartCard>

        <ChartCard title="As subestações por década de entrada em serviço" sub="As subestações da RNT, sem os postos de corte, pelo ano em que a instalação entrou em serviço"
          foot="Caracterização da RNT de 31 de dezembro de 2025, Anexo A. Uma subestação antiga pode ter equipamento recente.">
          <CountsChart data={subDecades} unit="Subestações" />
        </ChartCard>

        <ChartCard title="Os programas de fim de vida útil do PDIRG" ask="fim-de-vida" sub="Mil euros por ano propostos para 2026-2030, por grupo de programas e infraestrutura (somas nossas do Quadro 6-15)"
          legend={<Legend items={INFRAS.map(i => ({ label: i.label, color: i.color }))} />}
          foot={<>Proposta de PDIRG 2026-2035, ainda por aprovar. A regra IE≤5 usa o Indicador do Estado do Ativo, cuja escala a proposta não publica <SourceLink url={progUrl} /></>}>
          <ProgramsChart data={groups} />
        </ChartCard>

        <ChartCard title="Intervenções em ativos específicos propostas" sub="CAPEX proposto para 2026-2030, M€, pela infraestrutura; o estado de cada ativo está na legenda de cada barra"
          legend={<Legend items={INFRAS.map(i => ({ label: i.label, color: i.color }))} />}
          foot={<>Proposta de PDIRG 2026-2035, Quadros 6-16 a 6-23 <SourceLink url={d.intervencoes[0]?.url ?? ''} /></>}>
          <BarsChart data={interventions} unit="M€" digits={2} />
        </ChartCard>

        <ChartCard wide title="Os transformadores mais antigos" sub="Os dez de fabrico mais antigo, com a subestação, as tensões e a potência">
          <div className="v-table-wrap">
            <table className="v-table v-trf">
              <thead><tr><th>Unidade</th><th>Subestação</th><th>Tensões (kV)</th><th>Potência (MVA)</th><th>Fabrico</th><th>Em serviço</th></tr></thead>
              <tbody>
                {oldest.map(t => (
                  <tr key={t.sigla + t.unidade}>
                    <td>{t.unidade} <SourceLink url={t.url} /></td><td>{t.subestacao}</td><td>{t.tensoes}</td><td>{num(t.mva)}</td><td>{t.fabrico}</td><td>{t.servico}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </ChartCard>

        <ChecksCard title="O Anexo D coincide com a ERSE e com o Anexo A" checks={checks}
          sub="O número e a potência dos transformadores, no total e subestação a subestação" />
        <DiscrepancyCard title="Os programas de fim de vida útil, na proposta" items={discrepancies} />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
