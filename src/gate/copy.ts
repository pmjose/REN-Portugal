// Gate text, in European Portuguese. Rule: the gate never names, shows or hints at the brand behind it — no name,
// no logo, no brand colours. It only teases what the page is about: energy, a grid that never sleeps, and data.
export const gate = {
  badge: 'ACESSO RESTRITO · 2026',
  lines: [
    'A cada segundo, a energia atravessa um país inteiro.',
    'Milhares de quilómetros. Milhões de sinais. Nenhuma pausa.',
    'Por trás de cada interruptor, uma rede que nunca dorme.',
  ],
  /** Last line with its highlighted word: [before, highlight, after]. */
  last: ['Agora, essa rede vai aprender a ', 'pensar', '.'] as const,
  sub: 'Os dados também são energia. Está na hora de os pôr a trabalhar.',
  placeholder: 'Código de acesso',
  enter: 'Entrar',
  wrong: 'Código incorreto. Tente novamente.',
  ok: 'Acesso concedido',
  foot: 'CONFIDENCIAL · DEZEMBRO 2026',
};
