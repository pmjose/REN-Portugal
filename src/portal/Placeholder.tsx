/** The shape a view will take: an indicator row, two charts and a table. Also the loading state of real views. */
export default function Placeholder() {
  return (
    <div className="p-sk" aria-hidden>
      {[0, 1, 2, 3].map(i => (
        <div key={i} className="p-sk-card is-kpi">
          <span className="p-sk-line w45" />
          <span className="p-sk-line w70 is-big" />
          <span className="p-sk-line w35" />
        </div>
      ))}
      <div className="p-sk-card is-chart">
        <span className="p-sk-line w30" />
        <svg className="p-sk-wave" viewBox="0 0 400 140" preserveAspectRatio="none">
          <path d="M0 112 C 50 96, 80 44, 140 58 S 240 122, 300 72 S 370 34, 400 46" />
          <path className="is-soft" d="M0 124 C 60 116, 100 82, 160 92 S 260 128, 320 102 S 380 80, 400 86" />
        </svg>
      </div>
      <div className="p-sk-card is-chart">
        <span className="p-sk-line w30" />
        <div className="p-sk-bars">{[58, 82, 46, 70, 94, 52, 76, 64].map((h, i) => <span key={i} style={{ height: `${h}%` }} />)}</div>
      </div>
      <div className="p-sk-card is-table">
        <span className="p-sk-line w20" />
        {[0, 1, 2, 3, 4].map(r => <div key={r} className="p-sk-row"><span /><span /><span /><span /></div>)}
      </div>
    </div>
  );
}
