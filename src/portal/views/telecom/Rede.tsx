import { useTelecom } from '../../data/store';
import { num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { BarsChart } from '../../charts/distribuicao';
import { C } from '../../charts/scale';
import { ChartCard, Kpi, ViewLoading } from '../kit';
import { AreaFreshness, AreaProvenance, ChecksCard, CoworkButton, ReadingCard, SourceLink } from '../area-kit';

export default function Rede() {
  const s = useTelecom();
  if (s.status !== 'ready') return <ViewLoading state={s} />;
  const d = s.data;
  const page = d.paginas.rede;
  const pub = (id: string) => d.factos_publicados.find(x => x.id === id);
  const fibra = pub('TEL_FIBRA_KM'), dc = pub('TEL_CENTROS_DADOS'), op = pub('TEL_RECEITAS_OPERADORES'), vn = pub('TEL_VN_VAR');
  const markets = d.receitas.map((r, i) => ({ label: r.mercado, valor: r.pct, color: i ? C.eolica : C.hidrica }));
  const services = d.variacoes.map(v => ({ label: v.servico, v: v.var_pct }));
  const checks = d.verificacao.filter(c => c.pagina === 'Rede e serviços');
  const sources = d.fontes.filter(x => ['RI25'].includes(x.id));

  return (
    <div className="v-view">
      <div className="v-toolbar">
        <AreaFreshness meta={d.meta} published>A RENTELECOM, a empresa de telecomunicações do Grupo REN: a fibra ótica das redes de energia, os centros de dados e as receitas de 2025</AreaFreshness>
        <div className="v-toolbar-actions"><CoworkButton /></div>
      </div>

      <ReadingCard page={page} />

      <div className="v-kpis">
        <Kpi label="Cabo de fibra ótica" scope="RENTELECOM · 2025" value={num(fibra?.valor)} unit="km"
          delta={{ text: 'A maior e mais estável rede troncal neutra em Portugal, segundo a REN', tone: 'neutral' }}
          note={fibra ? <>Com o maior número de interligações entre Portugal e Espanha <SourceLink url={pub('TEL_REDE_NEUTRA')?.url ?? fibra.url} /></> : undefined} />
        <Kpi label="Centros de dados" scope="Ermesinde e Riba de Ave" value={num(dc?.valor)}
          delta={{ text: 'Serviços de alojamento para empresas', tone: 'neutral' }}
          note={dc ? <>Relatório Integrado 2025 <SourceLink url={dc.url} /></> : undefined} />
        <Kpi label="Receitas de operadores de telecomunicações" scope="2025 · do total das receitas" value={pct(op?.valor, 0)}
          delta={{ text: `${pct(pub('TEL_RECEITAS_EMPRESARIAL')?.valor, 0)} do mercado empresarial`, tone: 'neutral' }}
          note={op ? <>Relatório Integrado 2025 <SourceLink url={op.url} /></> : undefined} />
        <Kpi label="Volume de negócios da REN Telecom" scope="2025 · face a 2024" value={pct(vn?.valor, 0)}
          delta={{ text: `Aluguer de circuitos: ${pct(pub('TEL_CIRCUITOS_VAR')?.valor, 0)}, com o fim de contratos sobre ativos alienados pela concessionária`, tone: 'neutral' }}
          note={vn ? <>Projetos e serviços de gestão e manutenção mantiveram as receitas <SourceLink url={vn.url} /></> : undefined} />
      </div>

      <div className="v-grid">
        <ChartCard title="As receitas da REN Telecom por mercado" ask="telecom-receitas" sub="% das receitas de 2025"
          foot={<>Relatório Integrado 2025, REN Telecom <SourceLink url={d.receitas[0]?.url ?? ''} /></>}>
          <BarsChart data={markets} unit="%" />
        </ChartCard>

        <ChartCard title="As receitas por serviço face a 2024" ask="telecom-servicos" sub="Variação de 2024 para 2025, %, como a REN a publica"
          foot={<>O relatório dá a variação de cada serviço, sem os valores em euros. Relatório Integrado 2025 <SourceLink url={d.variacoes[0]?.url ?? ''} /></>}>
          <GroupedChart data={services} series={[{ key: 'v', label: 'Variação', color: C.gas }]} unit="%" digits={0} height={240} />
        </ChartCard>

        <ChecksCard title="As receitas somam o total" checks={checks} sub="Os dois mercados face ao total das receitas" />
      </div>
      <AreaProvenance meta={d.meta} sources={sources} />
    </div>
  );
}
