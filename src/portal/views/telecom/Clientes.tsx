import { Info } from 'lucide-react';
import { num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi } from '../kit';
import { RENOVACOES, SEGMENTOS, SERVICOS } from './exemplo';

const COUNTS = [{ key: 'clientes', label: 'Clientes', color: C.hidrica }, { key: 'contratos', label: 'Contratos ativos', color: C.eolica }];
const day = (s: string) => new Date(`${s}T12:00:00`).toLocaleDateString('pt-PT', { day: 'numeric', month: 'short', year: 'numeric' });

export default function Clientes() {
  const clientes = SEGMENTOS.reduce((a, x) => a + x.clientes, 0);
  const contratos = SEGMENTOS.reduce((a, x) => a + x.contratos, 0);
  return (
    <div className="v-view">
      <p className="v-sim"><Info size={14} aria-hidden />Exemplo ilustrativo: todos os números e clientes desta vista são inventados, para mostrar como vai ser. A REN Telecom não publica estes dados; a vista passa a ler os dados reais quando for ligada aos sistemas da REN.</p>

      <div className="v-kpis">
        <Kpi label="Clientes da REN Telecom" scope="Exemplo ilustrativo" value={num(clientes)} unit="clientes"
          delta={{ text: `${num(SEGMENTOS[0].clientes)} operadores de telecomunicações`, tone: 'neutral' }} note={<>Dados inventados</>} />
        <Kpi label="Contratos de serviço ativos" scope="Exemplo ilustrativo" value={num(contratos)} unit="contratos"
          delta={{ text: `${num(SERVICOS[0].contratos)} de aluguer de fibras óticas`, tone: 'neutral' }} note={<>Dados inventados</>} />
        <Kpi label="Contratos a renovar até junho" scope="Exemplo ilustrativo" value={num(23)} unit="contratos"
          delta={{ text: `O primeiro a ${day(RENOVACOES[0].fim)}`, tone: 'neutral' }} note={<>Dados inventados</>} />
        <Kpi label="Peso dos cinco maiores clientes" scope="Exemplo ilustrativo · nas receitas" value={pct(38, 0)}
          delta={{ text: 'Concentração da carteira', tone: 'neutral' }} note={<>Dados inventados</>} />
      </div>

      <div className="v-grid">
        <ChartCard title="Os clientes e os contratos por segmento" sub="Exemplo ilustrativo: clientes e contratos ativos em cada segmento que a REN Telecom serve"
          legend={<Legend items={COUNTS.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Os segmentos são os que o Relatório Integrado 2025 refere; os números são inventados</>}>
          <GroupedChart data={SEGMENTOS.map(x => ({ label: x.segmento, clientes: x.clientes, contratos: x.contratos }))} series={COUNTS} unit="exemplo" digits={0} />
        </ChartCard>

        <ChartCard title="Os contratos ativos por serviço" sub="Exemplo ilustrativo: contratos em cada linha de serviço"
          foot={<>As linhas de serviço são as do Relatório Integrado 2025; os números são inventados</>}>
          <GroupedChart data={SERVICOS.map(x => ({ label: x.servico, v: x.contratos }))} series={[{ key: 'v', label: 'Contratos', color: C.eolica }]} unit="exemplo" digits={0} height={240} />
        </ChartCard>

        <ChartCard wide title="Os contratos de clientes que renovam primeiro" sub="Exemplo ilustrativo: clientes e datas inventados">
          <div className="v-table-wrap">
            <table className="v-table v-renewals">
              <thead><tr><th>Cliente</th><th>Segmento</th><th>Serviço</th><th>Fim do contrato</th></tr></thead>
              <tbody>
                {RENOVACOES.map(x => (
                  <tr key={x.cliente}><td>{x.cliente}</td><td>{x.segmento}</td><td>{x.servico}</td><td>{day(x.fim)}</td></tr>
                ))}
              </tbody>
            </table>
          </div>
        </ChartCard>
      </div>
    </div>
  );
}
