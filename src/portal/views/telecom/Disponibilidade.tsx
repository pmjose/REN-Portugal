import { Info } from 'lucide-react';
import { num, pct } from '../../data/fmt';
import { GroupedChart } from '../../charts/empresa';
import { C } from '../../charts/scale';
import { Legend } from '../../charts/kit';
import { ChartCard, Kpi } from '../kit';
import { INCIDENTES, MINUTOS, NIVEIS } from './exemplo';

const SERVICES = [
  { key: 'fibra', label: 'Aluguer de fibras óticas', color: C.hidrica },
  { key: 'circuitos', label: 'Aluguer de circuitos', color: C.gas },
  { key: 'dc', label: 'Centros de dados', color: C.eolica },
];

export default function Disponibilidade() {
  const incidentes = INCIDENTES.reduce((a, x) => a + x.n, 0);
  return (
    <div className="v-view">
      <p className="v-sim"><Info size={14} aria-hidden />Exemplo ilustrativo: todos os números e clientes desta vista são inventados, para mostrar como vai ser. A REN Telecom não publica estes dados; a vista passa a ler os dados reais quando for ligada aos sistemas da REN.</p>

      <div className="v-kpis">
        {NIVEIS.map(x => (
          <Kpi key={x.servico} label={`Disponibilidade · ${x.servico.replace('Aluguer de ', '')}`} scope="Exemplo ilustrativo · janeiro a novembro" value={pct(x.obtido, 2)}
            delta={{ text: `Nível acordado: ${pct(x.acordado, 2)}`, tone: 'neutral' }} note={<>Dados inventados</>} />
        ))}
        <Kpi label="Incidentes com impacto nos clientes" scope="Exemplo ilustrativo · janeiro a novembro" value={num(incidentes)} unit="incidentes"
          delta={{ text: `${num(INCIDENTES[0].n)} por cortes de cabo em obras de terceiros`, tone: 'neutral' }} note={<>Dados inventados</>} />
      </div>

      <div className="v-grid">
        <ChartCard title="Os minutos sem serviço em cada mês" sub="Exemplo ilustrativo: minutos de indisponibilidade de cada serviço"
          legend={<Legend items={SERVICES.map(x => ({ label: x.label, color: x.color }))} />}
          foot={<>Números inventados, para mostrar a vista</>}>
          <GroupedChart data={MINUTOS.map(x => ({ label: x.mes, fibra: x.fibra, circuitos: x.circuitos, dc: x.dc }))} series={SERVICES} unit="minutos (exemplo)" digits={0} />
        </ChartCard>

        <ChartCard title="Os incidentes por causa" sub="Exemplo ilustrativo: incidentes com impacto nos clientes e horas médias até à reposição"
          foot={<>Números inventados, para mostrar a vista</>}>
          <GroupedChart data={INCIDENTES.map(x => ({ label: x.causa, v: x.n }))} series={[{ key: 'v', label: 'Incidentes', color: C.gas }]} unit="incidentes (exemplo)" digits={0} height={240} />
        </ChartCard>

        <ChartCard wide title="O nível de serviço acordado e o obtido" sub="Exemplo ilustrativo: disponibilidade acordada com os clientes e obtida de janeiro a novembro">
          <div className="v-table-wrap">
            <table className="v-table v-sla">
              <thead><tr><th>Serviço</th><th>Acordado</th><th>Obtido</th><th>Resultado</th></tr></thead>
              <tbody>
                {NIVEIS.map(x => (
                  <tr key={x.servico}><td>{x.servico}</td><td>{pct(x.acordado, 2)}</td><td>{pct(x.obtido, 2)}</td><td>{x.obtido >= x.acordado ? 'Cumprido' : 'Abaixo do acordado'}</td></tr>
                ))}
              </tbody>
            </table>
          </div>
        </ChartCard>
      </div>
    </div>
  );
}
