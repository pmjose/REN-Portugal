/** European Portuguese number style, as REN writes it: "9 895", "40,5" (no-break space between thousands). */
export function formatPt(v: number, decimals = 0, group = true): string {
  const [int, dec] = v.toFixed(decimals).split('.');
  const grouped = group ? int.replace(/\B(?=(\d{3})+(?!\d))/g, '\u00A0') : int;
  return dec ? `${grouped},${dec}` : grouped;
}
