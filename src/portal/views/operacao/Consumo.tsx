import type { Operacao } from '../../data/types';
import { useOperacao } from '../../data/store';
import { mes, num, pct, signed } from '../../data/fmt';
import { GrowthChart, ProfileChart, TempChart } from '../../charts/operacao';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, CoworkButton, ReadingCard } from '../area-kit';

type Sens = Operacao['sensibilidade'][number];
const at = (o: Operacao, year: number, h: number) => o.perfil.find(p => p.ano === year && p.hora === h)?.consumo ?? null;
const change = (a: number | null, b: number | null) => (a != null && b ? (100 * a) / b - 100 : null);

export default function Consumo() {
  const s = useOperacao();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const o = s.data;
  const page = o.paginas.consumo;
  const evo = o.evolucao.filter(e => e.var_12m != null);
  const now = evo[evo.length - 1];
  const sens = o.sensibilidade;
  const first: Sens | undefined = sens[0];
  const latest: Sens | undefined = sens[sens.length - 1];
  const years = [...new Set(o.perfil.map(p => p.ano))].sort();
  const y0 = years[0];
  const y1 = years[years.length - 1];
  const at13 = change(at(o, y1, 13), at(o, y0, 13));
  const at21 = change(at(o, y1, 21), at(o, y0, 21));
  const temps = o.dias_temperatura;
  const firstEvo = evo[0];

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={o.meta}>Evolução do consumo publicada pela REN até {mes(now.m)}, com a temperatura de cada dia útil</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis is-four">
        <Kpi label="Consumo dos últimos 12 meses" scope={`12 meses até ${mes(now.m)}`} value={`${signed(now.var_12m)}%`}
          delta={{ text: `Corrigido de temperatura e dias úteis: ${signed(now.var_12m_corrigida)}%`, tone: 'neutral' }}
          note="Face aos 12 meses anteriores, como a REN publica" />
        <Kpi label="Sensibilidade ao frio" scope={`Dias úteis de ${latest?.ano ?? ''}`} value={num(latest?.gwh_por_grau_dia, 2)} unit="GWh por grau-dia"
          delta={{ text: first && latest && first.ano !== latest.ano ? `${first.ano}: ${num(first.gwh_por_grau_dia, 2)} GWh por grau-dia` : '—', tone: 'neutral' }}
          note={latest ? `Regressão sobre ${latest.dias} dias úteis (R² ${num(latest.r2, 2)}); grau-dia de aquecimento abaixo de 16 °C` : undefined} />
        <Kpi label="Sensibilidade ao calor" scope={`Dias úteis de ${latest?.ano ?? ''}`} value={num(latest?.gwh_por_grau_dia_arrefecimento, 2)} unit="GWh por grau-dia"
          delta={{ text: first && latest && first.ano !== latest.ano ? `${first.ano}: ${num(first.gwh_por_grau_dia_arrefecimento, 2)} GWh por grau-dia` : '—', tone: 'neutral' }}
          note="Só os dias com grau-dia de arrefecimento, acima de 22 °C" />
        <Kpi label="Consumo às 21h na primavera" scope={`Dias úteis de abril e maio, ${y1} face a ${y0}`} value={`${signed(at21)}%`}
          delta={{ text: `Às 13h: ${signed(at13)}%`, tone: 'neutral' }}
          note={`${num(at(o, y0, 21))} → ${num(at(o, y1, 21))} MW médios às 21h; ${num(at(o, y0, 13))} → ${num(at(o, y1, 13))} MW às 13h`} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="Variação do consumo em 12 meses móveis" ask="evolucao"
          sub={`${mes(firstEvo.m)} a ${mes(now.m)} · % face aos 12 meses anteriores, publicada pela REN`}
          legend={<Legend items={[{ label: 'Em bruto', ink: true }, { label: 'Corrigida de temperatura e dias úteis', color: C.prev }]} />}
          foot="A correção retira o efeito de um ano mais frio ou mais quente e do número de dias úteis; a diferença entre as duas linhas é esse efeito.">
          <GrowthChart data={evo} />
        </ChartCard>

        <ChartCard title="Consumo e temperatura nos dias úteis" sub={`${temps.length} dias úteis dos últimos 12 meses · GWh por dia e temperatura média de Lisboa e Porto`} ask="temperatura"
          legend={<Legend items={[{ label: 'Um dia útil', color: C.hidrica }]} />}
          foot={`GWh a mais num dia útil por grau-dia de aquecimento: ${sens.map(x => `${x.ano} ${num(x.gwh_por_grau_dia, 2)}`).join(' · ')}.`}>
          <TempChart data={temps} />
        </ChartCard>

        <ChartCard title={`Um dia útil de primavera: ${y0} e ${y1}`} sub={`MW médios por hora, dias úteis de abril e maio, com a solar de ${y1}`} ask="perfil"
          legend={<Legend items={[{ label: String(y1), ink: true }, { label: String(y0), color: C.ano2023, dash: true }, { label: `Solar em ${y1}`, color: C.solar }]} />}
          foot={`Às 13h, quando a solar está no máximo, o consumo subiu ${pct(at13)}; às 21h subiu ${pct(at21)}.`}>
          <ProfileChart data={o.perfil} from={y0} to={y1} />
        </ChartCard>
      </div>
      <AreaProvenance meta={o.meta} />
    </div>
  );
}
