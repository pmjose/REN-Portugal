import { useState } from 'react';
import { useRede, useRntMap } from '../../data/store';
import { diaAno, num, signed } from '../../data/fmt';
import { InventoryChart, RntMapChart, SubstationsChart } from '../../charts/rede';
import { C, KV_COLOUR } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard } from '../area-kit';

const KVS = [400, 220, 150] as const;
const list = (xs: string[]) => (xs.length > 1 ? `${xs.slice(0, -1).join(', ')} e ${xs[xs.length - 1]}` : xs[0] ?? '');

export default function Ativos() {
  const s = useRede();
  const mp = useRntMap();
  const [show, setShow] = useState<Record<number, boolean>>({ 400: true, 220: true, 150: true });
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const r = s.data;
  const page = r.paginas.ativos;
  const inv = r.inventario;
  const last = inv[inv.length - 1];
  const first = inv[0];
  const subs = r.subestacoes.filter(x => x.tipo === 'Subestação').map(x => ({ ...x, total: x.transformacao_mva + x.autotransformacao_mva }));
  const byPower = [...subs].sort((a, b) => b.total - a.total);
  const biggest = byPower[0];
  const second = byPower.filter(x => x.total === byPower.find(y => y.total < biggest.total)?.total);
  const years = subs.map(x => x.ano).filter((y): y is number => y != null);
  const oldestYear = Math.min(...years);
  const newestYear = Math.max(...years);
  const oldest = subs.filter(x => x.ano === oldestYear).map(x => x.nome).sort((a, b) => a.localeCompare(b, 'pt'));
  const newest = subs.filter(x => x.ano === newestYear).map(x => x.nome).sort((a, b) => a.localeCompare(b, 'pt'));
  const longest = r.linhas.reduce((b, l) => (l.km > b.km ? l : b), r.linhas[0]);
  const auto = subs.reduce((t, x) => t + x.autotransformacao_mva, 0);
  const checks = r.verificacao.filter(c => !/TIE|ENF|Disponibilidade|atribuível/i.test(c.nome));
  const disc = r.discrepancias.filter(d => d.tema.startsWith('Postos de corte'));
  const sources = r.fontes.filter(x => ['CAR25', 'QS25', 'DHRE'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={r.meta} published>Inventário da RNT a 31 de dezembro de 2025: Caracterização da RNT (anexos A e B) e relatórios de qualidade de serviço da REN</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Circuitos de linha" scope={`31 de dezembro de ${last.ano}`} value={num(last.km)} unit="km"
          delta={{ text: `${signed(last.km - first.km, 0)} km desde ${first.ano} (${signed((100 * last.km) / first.km - 100)}%)`, tone: 'good' }}
          note={`400 kV ${num(last.km_400)} · 220 kV ${num(last.km_220)} · 150 kV ${num(last.km_150)} km`} />
        <Kpi label="Subestações" scope={`31 de dezembro de ${last.ano}`} value={num(last.subestacoes)}
          delta={{ text: `${first.ano}: ${num(first.subestacoes)}`, tone: 'neutral' }}
          note={`E ${num(last.postos)} postos de corte, seccionamento e transição`} />
        <Kpi label="Potência de transformação" scope={`31 de dezembro de ${last.ano}`} value={num(last.mva)} unit="MVA"
          delta={{ text: `${signed(last.mva - first.mva, 0)} MVA desde ${first.ano}`, tone: 'good' }}
          note={`Inclui ${num(auto)} MVA de autotransformação entre níveis da RNT`} />
        <Kpi label="Maior subestação" scope={`${biggest.nome}, ${biggest.concelho}`} value={num(biggest.total)} unit="MVA"
          delta={{ text: second.length ? `Seguem-se ${list(second.map(x => x.nome))}, com ${num(second[0].total)} MVA` : '—', tone: 'neutral' }}
          note={`${biggest.tensoes} kV · em serviço desde ${biggest.ano}`} />
        <Kpi label="Subestações mais antigas" scope="Ainda em serviço" value={String(oldestYear)}
          delta={{ text: list(oldest), tone: 'neutral' }}
          note={`A mais recente: ${list(newest)}, de ${newestYear}`} />
        <Kpi label="Circuito mais longo" scope={`${longest.kv} kV`} value={num(longest.km, 1)} unit="km"
          delta={{ text: `${longest.inicial} – ${longest.final}`, tone: 'neutral' }}
          note={`${num(longest.mva_inverno)} MVA no inverno, ${num(longest.mva_verao)} MVA no verão · ${longest.condutor}`} />
      </div>

      <div className="v-grid">
        <section className="v-card v-chart is-tall">
          <header className="v-card-head">
            <div>
              <h3 className="v-card-title">A rede de muito alta tensão</h3>
              <p className="v-card-sub">As linhas de 400, 220 e 150 kV e as subestações em Portugal continental, como estão mapeadas no OpenStreetMap</p>
            </div>
          </header>
          <div className="v-map-toggles" role="group" aria-label="Níveis de tensão">
            {KVS.map(kv => (
              <button key={kv} type="button" aria-pressed={show[kv]} onClick={() => setShow(v => ({ ...v, [kv]: !v[kv] }))}>
                <i style={{ background: KV_COLOUR[kv] }} aria-hidden />{kv} kV
              </button>
            ))}
          </div>
          {mp.status === 'ready' ? <RntMapChart map={mp.data} show={show} /> : <ViewLoading state={mp} />}
          {mp.status === 'ready' && (
            <footer className="v-card-foot">
              Traçado: <a href={mp.data.fonte.url} target="_blank" rel="noreferrer">{mp.data.fonte.nome}</a> ({mp.data.fonte.licenca}), obtido a {diaAno(mp.data.fonte.obtido_em)}; contorno: Natural Earth. O mapa mostra onde passam as linhas; os comprimentos oficiais são os publicados pela REN.
            </footer>
          )}
        </section>

        <ChartCard title="Circuitos de linha por tensão" sub={`${first.ano} a ${last.ano} · km no fim de cada ano`} ask="inventario"
          legend={<Legend items={KVS.map(kv => ({ label: `${kv} kV`, color: KV_COLOUR[kv] }))} />}>
          <InventoryChart data={inv} />
        </ChartCard>

        <ChartCard title="As maiores subestações" sub="MVA de transformação e de autotransformação a 31 de dezembro de 2025" ask="subestacoes"
          legend={<Legend items={[{ label: 'Transformação', color: C.hidrica }, { label: 'Autotransformação', color: C.eolica }]} />}>
          <SubstationsChart data={r.subestacoes} />
        </ChartCard>

        <ChecksCard title="Os totais coincidem com os anexos da Caracterização da RNT" checks={checks}
          sub={`Somados no Snowflake a partir das ${num(r.subestacoes.length)} instalações e dos ${num(r.linhas.length)} circuitos dos anexos A e B, e comparados com os totais publicados`} />
        <DiscrepancyCard title="Postos de corte: os documentos não dão o mesmo número" items={disc} wide />
      </div>
      <AreaProvenance meta={r.meta} sources={sources} />
    </div>
  );
}
