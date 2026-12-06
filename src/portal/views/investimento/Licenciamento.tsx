import { useInvestimento } from '../../data/store';
import { diaAno, factNum, factStr, num } from '../../data/fmt';
import { DecisionsChart, DurationsChart, type DecisionYear } from '../../charts/investimento';
import { DECISIONS } from '../../charts/investimento-series';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

// A SIAIA case name up to its first comma (the stretch or substation details follow it), at most 56 characters.
const short = (s: string) => {
  const t = s.replace(/\s*\(N[ºo°]\.? ?\d+\)\s*/, ' ').split(',')[0].trim();
  return t.length > 56 ? `${t.slice(0, 55).trimEnd()}…` : t;
};

export default function Licenciamento() {
  const s = useInvestimento();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.licenciamento;
  const f = page.factos;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const decided = d.aia.filter(a => a.data);
  const first = Math.min(...decided.map(a => +a.data!.slice(0, 4)));
  const last = Math.max(...decided.map(a => +a.data!.slice(0, 4)));
  const years: DecisionYear[] = [];
  for (let y = first; y <= last; y++) {
    const row: DecisionYear = { ano: y } as DecisionYear;
    for (const a of decided.filter(x => +x.data!.slice(0, 4) === y)) row[a.decisao!] = (row[a.decisao!] ?? 0) + 1;
    years.push(row);
  }
  const days = (a: (typeof d.aia)[number]) => Math.round((Date.parse(a.data!) - Date.parse(a.cp_fim!)) / 864e5);
  const durations = decided.filter(a => a.cp_fim && +a.data!.slice(0, 4) >= 2019)
    .sort((a, b) => a.data!.localeCompare(b.data!))
    .map(a => ({ projeto: short(a.projeto), nome: a.projeto, dias: days(a), data: a.data!, decisao: a.decisao! }));
  const recent = d.aia.filter(a => !a.data || +a.data.slice(0, 4) >= 2023);
  const dia = pub('AIA_DIA_2025'), km = pub('AIA_KM_2025'), limiar = pub('AIA_LIMIAR_KV'), risco = pub('RISCO_LICENCIAMENTO');
  const checks = d.verificacao.filter(c => c.pagina === 'Licenciamento ambiental');
  const sources = d.fontes.filter(x => ['SIAIA', 'RI25'].includes(x.id));
  const siaia = d.fontes.find(x => x.id === 'SIAIA')?.url ?? '';

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>Os processos de avaliação de impacte ambiental dos projetos do Grupo REN, desde 1995, no SIAIA da APA</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Processos de avaliação ambiental" scope={`Proponente do Grupo REN · desde ${factNum(f, 'primeiro_ano_com_decisao')}`} value={num(factNum(f, 'processos_com_proponente_ren_n'))}
          delta={{ text: `${num(factNum(f, 'favoraveis_condicionados_n'))} favoráveis condicionados e ${num(factNum(f, 'desfavoraveis_n'))} desfavoráveis`, tone: 'neutral' }}
          note={<>{num(factNum(f, 'processos_sem_decisao_registada_n'))} sem decisão registada. APA, SIAIA <SourceLink url={siaia} /></>} />
        <Kpi label="Decisões ambientais em 2025" scope="Relatório Integrado · DIA e DCAPE" value={num(dia?.valor)}
          delta={{ text: `${num(factNum(f, 'decisoes_ambientais_2024_n'))} em 2024 e ${num(factNum(f, 'decisoes_ambientais_2023_n'))} em 2023`, tone: 'neutral' }}
          note={km ? <>Abrangem cerca de {num(km.valor)} km de linhas de muito alta tensão <SourceLink url={km.url} /></> : undefined} />
        <Kpi label="Do fim da consulta à decisão" scope="Desde 2019 · cálculo nosso" value={num(factNum(f, 'dias_entre_o_fim_da_consulta_e_a_decisao_desde_2019_mediana_calculado'))} unit="dias"
          delta={{ text: `Mediana de ${num(factNum(f, 'processos_com_as_duas_datas_desde_2019_n'))} processos com as duas datas`, tone: 'neutral' }}
          note="Dias de calendário entre o fim da consulta pública e a decisão, no SIAIA" />
        <Kpi label="Decisão mais recente" scope={factStr(f, 'ultima_decisao_texto') || '—'} value={recent.find(a => a.data)?.decisao ?? '—'}
          delta={{ text: factStr(f, 'ultima_decisao') || '—', tone: 'neutral' }}
          note={<>APA, SIAIA <SourceLink url={recent.find(a => a.data)?.url ?? siaia} /></>} />
        <Kpi label="Quando há avaliação de impacte ambiental" scope="Linhas e condutas · Relatório Integrado" value={`${num(limiar?.valor)} kV`} unit={`e ${num(pub('AIA_LIMIAR_KM')?.valor)} km`}
          delta={{ text: `Condutas com mais de ${num(pub('AIA_LIMIAR_MM')?.valor)} mm e ${num(pub('AIA_LIMIAR_KM_GAS')?.valor)} km`, tone: 'neutral' }}
          note={limiar ? <>Linhas a partir desta tensão e com mais deste comprimento <SourceLink url={limiar.url} /></> : undefined} />
        <Kpi label="Risco de atraso no licenciamento" scope="Avaliação da REN · 2025" value="elevado"
          delta={{ text: 'Probabilidade alta, impacto muito alto', tone: 'neutral' }}
          note={risco ? <>Relatório Integrado 2025, gestão do risco <SourceLink url={risco.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="As decisões em cada ano, desde 1995" ask="aia-anos" sub="Processos com proponente do Grupo REN, pelo sentido da decisão da autoridade de avaliação de impacte ambiental"
          legend={<Legend items={DECISIONS.filter(x => years.some(y => y[x.key])).map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Uma decisão favorável condicionada aprova o projeto com condições. APA, SIAIA, lido a 6 de dezembro de 2026 <SourceLink url={siaia} /></>}>
          <DecisionsChart data={years} />
        </ChartCard>

        <ChartCard wide title="Do fim da consulta pública à decisão, desde 2019" ask="aia-prazos" sub="Dias de calendário em cada processo com as duas datas no SIAIA, por ordem da decisão (cálculo nosso)"
          foot={<>Processos sem a data da consulta pública no SIAIA ficam de fora. APA, SIAIA <SourceLink url={siaia} /></>}>
          <DurationsChart data={durations} />
        </ChartCard>

        <ChartCard wide title="Os processos desde 2023" sub="Decididos desde 2023 e sem decisão registada, com a ligação para cada um no SIAIA">
          <div className="v-table-wrap">
            <table className="v-table v-aia">
              <thead><tr><th>Projeto</th><th>Proponente</th><th>Consulta pública</th><th>Decisão</th><th>Data</th></tr></thead>
              <tbody>
                {recent.map(a => (
                  <tr key={a.n}>
                    <td>{a.projeto} <SourceLink url={a.url} /></td>
                    <td>{a.proponente.replace(/, SA$/, '').replace('REN - Rede Eléctrica Nacional', 'REN Rede Eléctrica')}</td>
                    <td>{a.cp_inicio && a.cp_fim ? `${diaAno(a.cp_inicio)} a ${diaAno(a.cp_fim)}` : '—'}</td>
                    <td>{a.decisao ?? 'Sem decisão registada'}</td>
                    <td>{a.data ? diaAno(a.data) : '—'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </ChartCard>

        <ChecksCard title="O SIAIA coincide com o Relatório Integrado" checks={checks}
          sub="As decisões favoráveis da APA em cada ano, contadas nos processos do SIAIA, face às que o Relatório Integrado publica" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
