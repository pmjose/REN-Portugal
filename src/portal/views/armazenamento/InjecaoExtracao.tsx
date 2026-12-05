import { useArmazenamento } from '../../data/store';
import { dia, factNum, factStr, mesNome, num, signed } from '../../data/fmt';
import { StorageFlowsChart, StorageNetChart, StorageYearsChart } from '../../charts/gnl';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

const signedPct = (v: number | null) => (v == null ? '—' : `${signed(v)}%`);

export default function InjecaoExtracao() {
  const s = useArmazenamento();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const a = s.data;
  const page = a.paginas['injecao-extracao'];
  const f = page.factos;
  const pub = (id: string) => a.factos_publicados.find(x => x.id === id);
  const day = a.dias[a.dias.length - 1];
  const month = a.meses[a.meses.length - 1];
  const y = Number(month.m.slice(0, 4));
  const scope = `Janeiro a ${mesNome(month.m)} de ${y}`;
  const extCom = pub('ARM_EXTRACAO_COMERCIAL'), extTec = pub('ARM_EXTRACAO_CAP_ALTA'), extLow = pub('ARM_EXTRACAO_CAP_BAIXA'), inj = pub('ARM_INJECAO_CAP');
  const mov25 = pub('ARM_MOVIMENTOS_2025'), ext25 = pub('ARM_EXTRACAO_MAX_2025'), inj25 = pub('ARM_INJECAO_MAX_2025');
  const above = inj?.valor != null ? a.dias.filter(d => (d.injecao ?? 0) > (inj.valor as number)) : [];
  const bothDays = a.dias.filter(d => d.d.slice(0, 4) === day.d.slice(0, 4) && (d.injecao ?? 0) > 0 && (d.extracao ?? 0) > 0).length;
  const winter = a.meses.filter(m => ['01', '02'].includes(m.m.slice(5, 7)));
  const winterOut = winter.filter(m => (m.injecao ?? 0) < (m.extracao ?? 0)).length;
  const winterAll = winter.length;
  const checks = a.verificacao.filter(c => c.pagina === 'Injeção e extração');
  const sources = a.fontes.filter(x => ['DT25', 'RI25', 'PDIRG'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={a.meta}>Injeção e extração no Carriço até {dia(day.d)}, dados diários e o quadro mensal do Data Hub desde 2010</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Gás injetado no ano" scope={scope} value={num(factNum(f, 'injecao_no_ano_gwh'))} unit="GWh"
          delta={{ text: `${signedPct(factNum(f, 'injecao_no_ano_var_pct'))} face ao mesmo período de ${y - 1}`, tone: 'neutral' }}
          note={`${num(factNum(f, 'injecao_no_mes_gwh'))} GWh em ${mesNome(month.m)}`} />
        <Kpi label="Gás extraído no ano" scope={scope} value={num(factNum(f, 'extracao_no_ano_gwh'))} unit="GWh"
          delta={{ text: `${signedPct(factNum(f, 'extracao_no_ano_var_pct'))} face ao mesmo período de ${y - 1}`, tone: 'neutral' }}
          note={`${num(factNum(f, 'extracao_no_mes_gwh'))} GWh em ${mesNome(month.m)}`} />
        <Kpi label="Maior extração num dia" scope={`1 de janeiro a ${dia(day.d)}`} value={num(factNum(f, 'maior_extracao_diaria_do_ano_gwh'))} unit="GWh"
          delta={{ text: `A ${factStr(f, 'maior_extracao_diaria_do_ano_dia_texto')}`, tone: 'neutral' }}
          note={extCom && extTec && extLow ? <>Capacidade comercial {num(extCom.valor, 1)} GWh/d; técnica {num(extTec.valor)} GWh/d com as cavidades acima de 60% e {num(extLow.valor)} abaixo <SourceLink url={extTec.url} /></> : undefined} />
        <Kpi label="Maior injeção num dia" scope={`1 de janeiro a ${dia(day.d)}`} value={num(factNum(f, 'maior_injecao_diaria_do_ano_gwh'))} unit="GWh"
          delta={{ text: `A ${factStr(f, 'maior_injecao_diaria_do_ano_dia_texto')}`, tone: 'neutral' }}
          note={inj ? <>Capacidade de injeção: {num(inj.valor)} GWh/d <SourceLink url={inj.url} /></> : undefined} />
        <Kpi label="Dias com movimento no ano" scope={`1 de janeiro a ${dia(day.d)}`} value={`${num(factNum(f, 'dias_com_injecao_no_ano_n'))} / ${num(factNum(f, 'dias_com_extracao_no_ano_n'))}`} unit="dias"
          delta={{ text: 'Com injeção / com extração', tone: 'neutral' }}
          note={`${num(bothDays)} ${bothDays === 1 ? 'dia teve' : 'dias tiveram'} as duas`} />
        <Kpi label="Injeção e extração em 2025" scope="Dados Técnicos 2025" value={num(mov25?.valor, 1)} unit="TWh"
          delta={{ text: `${num(factNum(f, 'injecao_e_extracao_2025_abaixo_de_2024_pct'))}% abaixo de 2024`, tone: 'neutral' }}
          note={ext25 && inj25 ? <>Máximos de 2025: extração de {num(ext25.valor, 1)} GWh a 13 de novembro, injeção de {num(inj25.valor, 1)} GWh a 11 de abril <SourceLink url={ext25.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="Injeção e extração, dia a dia" ask="movimentos-arm" sub={`Últimos 365 dias até ${dia(day.d)} · GWh; a extração abaixo de zero`}
          legend={<Legend items={[{ label: 'Injeção', color: C.carrico }, { label: 'Extração', color: C.gas }]} />}
          foot={`A injeção leva gás da rede de transporte para as cavidades; a extração devolve-o à rede. As linhas a tracejado são a capacidade de injeção e a de extração disponível para fins comerciais.${above.length ? ` Em ${num(above.length)} dos últimos 365 dias a injeção passou os ${num(inj?.valor)} GWh/d do PDIRG, até ${num(Math.max(...above.map(d => d.injecao ?? 0)))} GWh.` : ''}`}>
          <StorageFlowsChart data={a.dias} injecao={inj?.valor ?? null} extracao={extCom?.valor ?? null} />
        </ChartCard>

        <ChartCard title="O saldo de cada mês desde 2010" ask="saldo-arm" sub="Injeção menos extração, GWh, do quadro mensal da REN"
          legend={<Legend items={[{ label: 'Mais injetado do que extraído', color: C.carrico }, { label: 'Mais extraído', color: C.gas }]} />}
          foot={`Em janeiro e fevereiro, o armazenamento perdeu gás em ${num(winterOut)} dos ${num(winterAll)} meses desde 2010; nos outros meses, o saldo muda de ano para ano (cálculo nosso).`}>
          <StorageNetChart data={a.meses} />
        </ChartCard>

        <ChartCard title="Injeção e extração por ano" sub={`GWh desde 2010; ${y}* de janeiro a ${mesNome(month.m)}`}
          legend={<Legend items={[{ label: 'Injeção', color: C.carrico }, { label: 'Extração', color: C.gas }]} />}>
          <StorageYearsChart data={a.anual} />
        </ChartCard>

        <ChecksCard title="Os movimentos coincidem com os Dados Técnicos" checks={checks}
          sub="Os dias e o quadro mensal do Data Hub comparados com os relatórios de 2025" />
      </div>
      <AreaProvenance meta={a.meta} sources={sources} datahub />
    </div>
  );
}
