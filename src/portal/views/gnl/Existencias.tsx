import { useGnl } from '../../data/store';
import { dia, factNum, factStr, num, pct } from '../../data/fmt';
import { GnlSendoutChart, StockRangeChart } from '../../charts/gnl';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, DiscrepancyCard, ReadingCard, SourceLink } from '../area-kit';

export default function Existencias() {
  const s = useGnl();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const t = s.data;
  const page = t.paginas.existencias;
  const f = page.factos;
  const pub = (id: string) => t.factos_publicados.find(x => x.id === id);
  const day = t.dias[t.dias.length - 1];
  const y = Number(day.d.slice(0, 4));
  const comercial = pub('GNL_SINES_COMERCIAL'), rececao = pub('SINES_RECECAO'), regas = pub('SINES_REGASEIFICACAO'), regasH = pub('GNL_REGAS_M3NH');
  const tanquesP = pub('GNL_TANQUES_PDIRG'), tanquesR = pub('GNL_TANQUES_RI'), max25 = pub('GNL_EMISSAO_MAX_2025');
  const ref = factNum(f, 'referencia_da_percentagem_do_data_hub_gwh_calculado');
  const entsog = t.capacidades.find(c => c.sentido === 'entry')?.gwh_d ?? null;
  const checks = t.verificacao.filter(c => c.pagina === 'Existências e regaseificação');
  const discrepancies = t.discrepancias.filter(d => d.pagina === 'terminal-gnl/existencias');
  const sources = t.fontes.filter(x => ['PDIRG', 'RI25', 'DT25', 'ENTSOG'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={t.meta}>Emissão e existências do terminal de Sines até {dia(day.d)}, dados diários do Data Hub desde 2010</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Maior emissão diária do ano" scope={`1 de janeiro a ${dia(day.d)}`} value={num(factNum(f, 'maior_emissao_diaria_do_ano_gwh'))} unit="GWh"
          delta={{ text: `A ${factStr(f, 'maior_emissao_diaria_do_ano_dia_texto')}`, tone: 'neutral' }}
          note={max25 ? <>Em 2025: {num(max25.valor, 1)} GWh a 14 de janeiro <SourceLink url={max25.url} /></> : undefined} />
        <Kpi label="Emissão média por dia" scope="Últimos 365 dias · cálculo nosso" value={num(factNum(f, 'emissao_media_diaria_365_dias_gwh_calculado'))} unit="GWh"
          delta={{ text: `${pct(factNum(f, 'uso_medio_da_capacidade_comercial_365_dias_pct_calculado'))} da capacidade disponível para fins comerciais`, tone: 'neutral' }}
          note={comercial ? <>Capacidade comercial de {num(comercial.valor)} GWh/d <SourceLink url={comercial.url} /></> : undefined} />
        <Kpi label="Dias perto do limite comercial" scope="Últimos 365 dias · cálculo nosso" value={num(factNum(f, 'dias_acima_de_90_pct_da_capacidade_comercial_365_dias_n'))} unit="dias"
          delta={{ text: comercial ? `Com a emissão a 90% ou mais de ${num(comercial.valor)} GWh/d` : '—', tone: 'neutral' }}
          note={rececao ? <>A rede pode receber até {num(rececao.valor)} GWh/d de Sines <SourceLink url={rececao.url} /></> : undefined} />
        <Kpi label="Existências de GNL no ano" scope={`1 de janeiro a ${dia(day.d)}`} value={`${num(factNum(f, 'existencias_minimas_do_ano_gwh'))} a ${num(factNum(f, 'existencias_maximas_do_ano_gwh'))}`} unit="GWh"
          delta={{ text: `Mínimo e máximo · média de ${num(factNum(f, 'existencias_medias_do_ano_gwh_calculado'))} GWh (cálculo nosso)`, tone: 'neutral' }}
          note="O gás liquefeito nos tanques no fim de cada dia" />
        <Kpi label="Capacidade dos tanques" scope="Três tanques, 2x 120 000 e 1x 150 000 m3" value={num(factNum(f, 'capacidade_dos_tanques_m3'))} unit="m3 de GNL"
          delta={{ text: tanquesP && tanquesR ? `${num(tanquesP.valor)} GWh no PDIRG, ${num(tanquesR.valor)} GWh no Relatório Integrado` : '—', tone: 'neutral' }}
          note={tanquesP && tanquesR ? <>Os dois documentos dão energias diferentes para os mesmos tanques <SourceLink url={tanquesP.url} /> <SourceLink url={tanquesR.url} /></> : undefined} />
        <Kpi label="Regaseificação instalada" scope="PDIRG 2026-2035" value={num(regas?.valor)} unit="GWh/d"
          delta={{ text: regasH ? `${num(regasH.valor)} m3(n)/h numa hora` : '—', tone: 'neutral' }}
          note={regas ? <>Receção na rede {num(rececao?.valor)} GWh/d; disponível para fins comerciais {num(comercial?.valor)} GWh/d <SourceLink url={regas.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard wide title="Emissão para a rede, dia a dia" ask="emissao-gnl" sub={`Últimos 365 dias até ${dia(day.d)} · GWh, com as capacidades publicadas`}
          foot={`A emissão é o gás regaseificado que entra na rede de transporte. A capacidade comercial é a que a REN oferece ao mercado${entsog != null ? ` (a ENTSOG publica ${num(entsog)} GWh/d como capacidade técnica firme de Sines)` : ''}; a de receção, o que a rede pode receber de Sines.`}>
          <GnlSendoutChart data={t.dias} comercial={comercial?.valor ?? null} rececao={rececao?.valor ?? null} />
        </ChartCard>

        <ChartCard wide title="As existências de GNL ao longo do ano" ask="existencias-gnl" sub={`${y} e ${y - 1} dia a dia, e o mínimo e o máximo de cada dia de 2014 a ${y - 1}, GWh`}
          legend={<Legend items={[{ label: String(y), ink: true }, { label: String(y - 1), color: C.backtest, dash: true }, { label: `2014 a ${y - 1}`, color: C.media, band: true }]} />}
          foot={`A percentagem de existências do Data Hub divide por cerca de ${num(ref)} GWh desde 2014, um valor que não encontrámos publicado (cálculo nosso, a partir dos dois valores de cada dia).`}>
          <StockRangeChart years={t.existencias_anos} current={y} from={2014} />
        </ChartCard>

        <ChecksCard title="A emissão coincide com o quadro da REN" checks={checks}
          sub="Os dias do Data Hub comparados com o quadro mensal do terminal e com os relatórios de 2025" />
        <DiscrepancyCard title="A energia dos tanques, nos relatórios" items={discrepancies} />
      </div>
      <AreaProvenance meta={t.meta} sources={sources} datahub />
    </div>
  );
}
