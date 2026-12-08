import { useCompras } from '../../data/store';
import { num } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const YEARS = [
  { key: 'y2024', ano: '2024', label: '2024', color: C.anterior },
  { key: 'y2025', ano: '2025', label: '2025', color: C.hidrica },
  { key: 'y2026', ano: '2026', label: '2026', color: C.atual },
];
const day = (s: string) => new Date(`${s}T12:00:00`).toLocaleDateString('pt-PT', { day: 'numeric', month: 'short', year: 'numeric' });
const plus = (s: string, days: number) => new Date(new Date(`${s}T12:00:00`).getTime() + days * 864e5).toISOString().slice(0, 10);

export default function Contratos() {
  const s = useCompras();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.contratos;
  const c = d.contratos;
  const hoje = d.hoje;
  const ofYear = (y: string) => c.filter(x => x.data_celebracao.startsWith(y));
  const eur = (xs: typeof c) => xs.reduce((a, x) => a + x.preco_eur, 0);
  const running = c.filter(x => x.fim_calculado >= hoje);
  const soon = running.filter(x => x.fim_calculado <= plus(hoje, 180));
  const companies = [...new Set(c.map(x => x.empresa))].sort((a, b) => eur(c.filter(x => x.empresa === b)) - eur(c.filter(x => x.empresa === a)));
  const byCompany = companies.map(k => ({ label: k, ...Object.fromEntries(YEARS.map(y => [y.key, eur(ofYear(y.ano).filter(x => x.empresa === k)) / 1e6])) }));
  const procedures = [...new Set(c.map(x => x.procedimento))].sort((a, b) => c.filter(x => x.procedimento === b).length - c.filter(x => x.procedimento === a).length);
  const byProcedure = procedures.map(p => ({ label: p, ...Object.fromEntries(YEARS.map(y => [y.key, ofYear(y.ano).filter(x => x.procedimento === p).length])) }));
  const next = [...running].sort((a, b) => a.fim_calculado.localeCompare(b.fim_calculado)).slice(0, 12);
  const base = d.fontes.find(x => x.id === 'BASE_IMPIC')?.url ?? '';
  const sources = d.fontes.filter(x => ['BASE_IMPIC', 'BASE'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>Os contratos que as empresas do Grupo REN publicaram no portal BASE dos contratos públicos, celebrados desde 2024</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Contratos publicados no BASE" scope="Celebrados em 2025 · cálculo nosso" value={num(ofYear('2025').length)} unit="contratos"
          delta={{ text: `${num(ofYear('2024').length)} em 2024 e ${num(ofYear('2026').length)} em 2026`, tone: 'neutral' }}
          note={<>IMPIC, dados abertos do portal BASE <SourceLink url={base} /></>} />
        <Kpi label="Valor dos contratos de 2025" scope="Preço contratual inicial · cálculo nosso" value={num(eur(ofYear('2025')) / 1e6, 2)} unit="M€"
          delta={{ text: `${num(eur(ofYear('2024')) / 1e6, 2)} M€ em 2024`, tone: 'neutral' }}
          note={<>Sem as modificações publicadas depois <SourceLink url={base} /></>} />
        <Kpi label="Contratos em execução" scope={`A ${day(hoje)} · cálculo nosso`} value={num(running.length)} unit="contratos"
          delta={{ text: 'Pela data de celebração e o prazo de execução', tone: 'neutral' }}
          note={<>O BASE não publica o fim dos contratos da REN</>} />
        <Kpi label="Terminam nos próximos 180 dias" scope="Cálculo nosso" value={num(soon.length)} unit="contratos"
          delta={{ text: next[0] ? `O primeiro a ${day(next[0].fim_calculado)}` : 'Nenhum', tone: 'neutral' }}
          note={<>Data de celebração mais o prazo de execução</>} />
      </div>

      <div className="v-grid">
        <ChartCard title="O valor dos contratos por empresa" ask="contratos-empresas" sub="M€ de preço contratual inicial, por ano de celebração (cálculo nosso)"
          legend={<Legend items={YEARS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Os contratos de 2026 vão até ao início de dezembro. IMPIC, portal BASE <SourceLink url={base} /></>}>
          <GroupedChart data={byCompany} series={YEARS} unit="M€" digits={2} />
        </ChartCard>

        <ChartCard title="Os procedimentos de contratação" ask="contratos-procedimentos" sub="Contratos por procedimento e por ano de celebração (cálculo nosso)"
          legend={<Legend items={YEARS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Como o portal BASE os classifica <SourceLink url={base} /></>}>
          <GroupedChart data={byProcedure} series={YEARS} unit="contratos" digits={0} />
        </ChartCard>

        <ChartCard wide title="Os próximos contratos a terminar" sub="O objeto e o adjudicatário como o BASE os publica; o fim é a data de celebração mais o prazo de execução publicado (cálculo nosso)">
          <div className="v-table-wrap">
            <table className="v-table v-contracts">
              <thead><tr><th>Objeto</th><th>Empresa</th><th>Adjudicatário</th><th>Procedimento</th><th>Preço contratual</th><th>Celebração</th><th>Fim</th></tr></thead>
              <tbody>
                {next.map(x => (
                  <tr key={x.id}>
                    <td data-verbatim>{x.objeto} <SourceLink url={x.url} /></td>
                    <td>{x.empresa}</td>
                    <td data-verbatim>{x.adjudicatarios}</td>
                    <td>{x.procedimento}</td>
                    <td>{num(x.preco_eur, 2)} €</td>
                    <td>{day(x.data_celebracao)}</td>
                    <td>{day(x.fim_calculado)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </ChartCard>
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
