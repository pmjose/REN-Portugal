import { useRegulacao } from '../../data/store';
import { num } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const MESES = ['jan.', 'fev.', 'mar.', 'abr.', 'mai.', 'jun.', 'jul.', 'ago.', 'set.', 'out.', 'nov.', 'dez.'];
const EVIDENCE = [
  { key: 'entrega', label: 'Com entrega pública datada', color: C.atual },
  { key: 'referencia', label: 'Com referência pública', color: C.hidrica },
  { key: 'nenhuma', label: 'Sem evidência pública', color: C.anterior },
];
const day = (s: string) => new Date(`${s}T12:00:00`).toLocaleDateString('pt-PT', { day: 'numeric', month: 'long', year: 'numeric' });
const kind = (t: string | null) => t ?? 'nenhuma';

export default function Reporte() {
  const s = useRegulacao();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.reporte;
  const o = d.obrigacoes;
  const count = (t: string) => o.filter(x => kind(x.evid_tipo) === t).length;
  const next = o.reduce((m, x) => (x.proximo_prazo < m ? x.proximo_prazo : m), o[0]?.proximo_prazo ?? '');
  const due = o.filter(x => x.proximo_prazo === next);
  const qs = o.find(x => x.id === 'rqs-121-relatorio-qs-rnt');
  const byMonth = MESES.map((m, i) => ({ label: m, ...Object.fromEntries(EVIDENCE.map(e => [e.key, o.filter(x => x.mes === i + 1 && kind(x.evid_tipo) === e.key).length])) }));
  const companies = ['REN Rede Elétrica', 'REN Gasodutos', 'REN Atlântico', 'REN Armazenagem', 'REN Portgás'];
  const byCompany = companies.map(k => ({ label: k, ...Object.fromEntries(EVIDENCE.map(e => [e.key, o.filter(x => x.empresas.split('; ').includes(k) && kind(x.evid_tipo) === e.key).length])) }));
  const sources = d.fontes.filter(x => x.id.startsWith('REP_'));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>O que as empresas reguladas do Grupo REN têm de enviar à ERSE e à DGEG, e quando, segundo os regulamentos e os decretos-lei em vigor</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Obrigações de reporte" scope="As principais, recorrentes · cálculo nosso" value={num(o.length)} unit="obrigações"
          delta={{ text: `${num(count('entrega'))} com entrega pública datada`, tone: 'neutral' }}
          note={<>Regulamentos da ERSE e decretos-lei, com a página de cada prazo</>} />
        <Kpi label="Com referência pública" scope="A ERSE usou a informação, ou a REN publicou-a" value={num(count('referencia'))} unit="obrigações"
          delta={{ text: `${num(count('nenhuma'))} sem evidência pública`, tone: 'neutral' }}
          note={<>Sem evidência pública não quer dizer que a obrigação falhou</>} />
        <Kpi label="Próximo prazo" scope="A partir de hoje · cálculo nosso" value={next ? day(next) : '—'}
          delta={{ text: due.map(x => x.obrigacao).join(' e '), tone: 'neutral' }}
          note={<>Pelo prazo e pela periodicidade de cada obrigação</>} />
        <Kpi label="Qualidade de serviço da RNT, 2025" scope="Relatório enviado à ERSE" value={qs?.evid_data ? day(qs.evid_data) : '—'}
          delta={{ text: 'O prazo de 31 de maio calhou a um domingo', tone: 'neutral' }}
          note={qs?.evid_url ? <>ERSE, relatório da qualidade de serviço de 2025 <SourceLink url={qs.evid_url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="Os prazos de reporte ao longo do ano" ask="reporte-meses" sub="Obrigações com prazo em cada mês, pela evidência pública da última entrega (cálculo nosso)"
          legend={<Legend items={EVIDENCE.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Os planos de rede são de dois em dois anos: o PDIRT e o PDIRG nos anos ímpares, o PDIRD-G nos anos pares</>}>
          <GroupedChart data={byMonth} series={EVIDENCE} unit="obrigações" digits={0} height={240} />
        </ChartCard>

        <ChartCard title="As obrigações de cada empresa" ask="reporte-empresas" sub="Obrigações por empresa, pela evidência pública; uma obrigação de várias empresas conta para cada uma (cálculo nosso)"
          legend={<Legend items={EVIDENCE.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>O relatório anual da qualidade de serviço cabe aos «operadores de redes»: a REN Rede Elétrica, a REN Gasodutos e a REN Portgás <SourceLink url={qs?.url ?? ''} /></>}>
          <GroupedChart data={byCompany} series={EVIDENCE} unit="obrigações" digits={0} height={240} />
        </ChartCard>

        <ChartCard wide title="O calendário de reporte" sub="Cada obrigação com o prazo que o texto legal escreve, a base legal e o que está publicado sobre a última entrega">
          <div className="v-table-wrap">
            <table className="v-table v-reporting">
              <thead><tr><th>Prazo</th><th>Obrigação</th><th>Empresas</th><th>Base legal</th><th>O que está publicado</th></tr></thead>
              <tbody>
                {o.map(x => (
                  <tr key={x.id}>
                    <td>{x.prazo_texto}</td>
                    <td>{x.obrigacao}{x.destinatario !== 'ERSE' ? ` · ${x.destinatario}` : ''}</td>
                    <td>{x.empresas.replaceAll('; ', ', ')}</td>
                    <td>{x.base_legal} <SourceLink url={x.url} /></td>
                    <td>{x.evid_texto && x.evid_url ? <>{x.evid_texto} <SourceLink url={x.evid_url} /></> : 'Sem evidência pública'}</td>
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
