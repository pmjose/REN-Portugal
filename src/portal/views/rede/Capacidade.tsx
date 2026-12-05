import { useRede } from '../../data/store';
import { num, pct } from '../../data/fmt';
import { CommittedChart } from '../../charts/rede';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const list = (xs: string[]) => (xs.length > 1 ? `${xs.slice(0, -1).join(', ')} e ${xs[xs.length - 1]}` : xs[0] ?? '');

export default function Capacidade() {
  const s = useRede();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const r = s.data;
  const page = r.paginas.capacidade;
  const attr = [...r.capacidade_atribuivel].sort((a, b) => a.ordem - b.ordem);
  const attrTotal = attr.reduce((t, a) => t + a.mva, 0);
  const now = attr.filter(a => a.horizonte === String(r.meta.ano)).reduce((t, a) => t + a.mva, 0);
  // Annex N: capacity given to generation (not UPP/UPAC) and to UPP/UPAC are separate columns that add up.
  const com = r.capacidade_comprometida.map(c => ({ ...c, total: c.mva + c.upp_upac_mva })).filter(c => c.total > 0).sort((a, b) => b.total - a.total);
  const mainTotal = com.reduce((t, c) => t + c.mva, 0);
  const uppTotal = com.reduce((t, c) => t + c.upp_upac_mva, 0);
  const top = com[0];
  const next = com.slice(1, 3);
  const procs = [...new Set(r.leiloes.map(l => l.procedimento))];
  const cap = (proc: string) => r.leiloes_factos.find(x => x.nome.toLowerCase().includes(proc.includes('autónomo') ? 'armazenamento autónomo' : 'renováveis com armazenamento'));
  const deadline = r.leiloes_factos.find(x => x.nome.startsWith('Fim do prazo'));
  const until = deadline?.citacao?.match(/(\d{1,2}) de (\p{L}+) de (\d{4})/u);
  const checks = r.verificacao.filter(c => /atribuível/i.test(c.nome));
  const sources = r.fontes.filter(x => ['CAR25', 'DGEG26', 'DGEG26CS', 'DGEGATA'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={r.meta} published>Caracterização da RNT a 31 de dezembro de 2025 (anexo N) e os procedimentos concorrenciais de 2026 da DGEG</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Capacidade ainda atribuível" scope="Caracterização da RNT, 31-12-2025" value={num(attrTotal)} unit="MVA"
          delta={{ text: `${num(now)} MVA disponíveis em ${r.meta.ano}`, tone: 'good' }}
          note="Para ligar nova produção, no conjunto da rede de transporte" />
        <Kpi label="Já atribuída, por ligar" scope="Caracterização da RNT, 31-12-2025" value={num(mainTotal + uppTotal)} unit="MVA"
          delta={{ text: `Em ${num(com.length)} instalações da RNT`, tone: 'neutral' }}
          note={`${num(mainTotal)} MVA a centros produtores e ${num(uppTotal)} MVA a unidades de pequena produção e de autoconsumo (UPP e UPAC)`} />
        <Kpi label="Mais capacidade atribuída por ligar" scope={top.instalacao} value={num(top.total)} unit="MVA"
          delta={{ text: next.length ? `Seguem-se ${list(next.map(c => `${c.instalacao} (${num(c.total)})`))}` : '—', tone: 'neutral' }}
          note={`As três somam ${num(top.total + next.reduce((t, c) => t + c.total, 0))} MVA, UPP e UPAC incluídas`} />
        {procs.map(p => {
          const lots = r.leiloes.filter(l => l.procedimento === p);
          const c = cap(p);
          return (
            <Kpi key={p} label={`Leilão de ${p.toLowerCase()}`} scope="DGEG, 2026" value={num(c?.valor)} unit="MVA no máximo"
              delta={{ text: `${lots.length} lotes com ${num(lots.reduce((t, l) => t + l.mva, 0))} MVA disponíveis`, tone: 'neutral' }}
              note={c ? <>Os lotes competem pela capacidade do procedimento <SourceLink url={c.url} /></> : undefined} />
          );
        })}
        <Kpi label="Fim das candidaturas" scope="Leilões de 2026" value={until ? `${until[1]} de ${until[2]}` : '—'}
          delta={{ text: until ? `de ${until[3]}` : '—', tone: 'warn' }}
          note={deadline ? <>Ata n.º 2 do júri dos procedimentos <SourceLink url={deadline.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="De onde vem a capacidade ainda atribuível" sub="MVA por origem e quando fica disponível, segundo a REN" ask="atribuivel"
          foot="O PDIRT é o Plano de Desenvolvimento e Investimento da Rede de Transporte; o de 2025-2034 aguarda aprovação.">
          <div className="v-table-wrap">
            <table className="v-table v-records v-attr">
              <thead><tr><th>Origem</th><th>MVA</th><th>Quando</th><th>Parte</th></tr></thead>
              <tbody>
                {attr.map(a => (
                  <tr key={a.ordem}>
                    <td>{a.descricao}</td>
                    <td><b>{num(a.mva)}</b></td>
                    <td>{a.horizonte}</td>
                    <td>{pct((100 * a.mva) / attrTotal)}<span className="v-bar-cell" aria-hidden><i style={{ width: `${(100 * a.mva) / attrTotal}%` }} /></span></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </ChartCard>

        <ChartCard wide title="Capacidade atribuída por ligar, por instalação" sub="As 15 instalações com mais MVA atribuídos a produção que ainda não estava ligada a 31-12-2025" ask="comprometida"
          legend={<Legend items={[{ label: 'Atribuída (não UPP/UPAC)', color: C.importacao }, { label: 'Atribuída a UPP/UPAC', color: C.solar }]} />}
          foot="Duas colunas do anexo N da Caracterização da RNT, que se somam: a capacidade atribuída a centros produtores e a atribuída a unidades de pequena produção e de autoconsumo.">
          <CommittedChart data={r.capacidade_comprometida} />
        </ChartCard>

        <section className="v-card is-wide">
          <header className="v-card-head">
            <div>
              <h3 className="v-card-title">Os lotes dos leilões de 2026</h3>
              <p className="v-card-sub">Instalações da RNT a 400 kV postas a concurso pela DGEG, com a capacidade de injeção disponível em cada lote</p>
            </div>
          </header>
          <div className="v-table-wrap">
            <table className="v-table v-lots">
              <thead><tr><th>Procedimento</th><th>Lote</th><th>MVA</th><th>Fonte</th></tr></thead>
              <tbody>
                {r.leiloes.map(l => (
                  <tr key={l.procedimento + l.lote}><td>{l.procedimento}</td><td><b>{l.lote}</b></td><td>{num(l.mva)}</td><td><SourceLink url={l.url} /></td></tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>

        <ChecksCard title="A capacidade atribuível soma o total publicado" checks={checks}
          sub={`As ${num(r.capacidade_atribuivel.length)} parcelas do anexo N somadas no Snowflake e comparadas com o total da Caracterização da RNT`} />
      </div>
      <AreaProvenance meta={r.meta} sources={sources} />
    </div>
  );
}
