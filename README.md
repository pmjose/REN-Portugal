# REN × Snowflake

A gated story page for **REN — Redes Energéticas Nacionais**, in European Portuguese: why the Snowflake AI Data Cloud
fits REN's electricity, gas and operations data.

**Live:** https://pmjose.github.io/REN-Portugal/ · **Access code:** `Snow2026` (case-sensitive)

## What it does

1. **Gate** (`src/gate/`): a dark, brand-neutral teaser. Nothing on it names or shows REN: not the text, the tab
   title, the icon or the link preview. A canvas flow field of light particles drifts and swirls around the pointer.
2. **Reveal** (`src/reveal/`): on the right code the particles stream into REN's two-triangle mark (official lime
   `#B7D43D` and sky `#63C5F0`), light bursts out between the triangles, the mark zooms toward the camera and parts
   like doors to uncover the page. About 3.9 s; a plain crossfade with *reduce motion* turned on.
3. **Page** (`src/site/`): REN-branded with the official logo, colours and fonts (Mulish, Lato). Light theme by
   default with a dark toggle. Sections: hero with a living map of Portugal, REN in numbers, the platform, nine
   benefits, a simulated Snowflake CoWork conversation, a roadmap, why Snowflake, and next steps.
4. **Portal** (`src/portal/`, at `#/portal`): **REN Insights**, the analytics portal REN would run on Snowflake. A
   navy sidebar with every area of the group (Visão geral, Eletricidade, Gás, Ativos e território, Negócios,
   Empresa), a glass top bar with breadcrumbs and ⌘K search, a home directory, and one page per area with its views
   as tabs. Reached from *Portal* in the page's top bar and from the closing section; the gate also guards it, and a
   portal link opened while locked plays the gate and the reveal first.

The code is checked in the browser, so it screens casual visitors rather than protecting anything. One unlock lasts
for the browser tab; *Rever a abertura* in the footer (or *Bloquear* in the portal) locks the page and plays the gate
again.

### The portal menu

`src/portal/menu.ts` is the single source for the sidebar, the search, the breadcrumbs and the home directory (whose
area and view counts are derived from it). Areas and views are named in REN's own terms (the Data Hub's balanço
diário and mensal, RNT and RNTG, the Sines LNG terminal, Carriço storage, REN Portgás, RENTELECOM, PDIRT and PDIRGN,
ERSE). Each area names the REN company that owns it and where its figures will come from: the public **Data Hub
REN** API (`servicebus.ren.pt/datahubapi`), **REN's publications**, or an **illustrative example** where the data
sits in REN's internal systems.

This first phase is the shell and the menu: every view is marked *Em preparação* and shows the layout it will take,
with no figures. The Data Hub API does not send CORS headers, so the content phase will fetch it on a schedule into
static JSON rather than call it from the browser.

## Content and sources

All text and figures live in `src/site/content.ts`. REN figures come from ren.pt (O que fazemos; 9M2026 results,
11 Nov 2026; consumption statistics, 3 Dec 2026; energy transition) and are cited on the page. The CoWork examples
are illustrative and use made-up data, which the page says. The map links are illustrative, not REN's real network.

Logos: `public/brand/ren-logo.svg`, `ren-logo-white.svg` and `ren-mark.svg` are the official files from ren.pt;
`snowflake-logo.svg` and `snowflake-mark.svg` are the official Snowflake logo and mark. Both are trademarks of their
owners.

## Develop

```bash
npm install
npm run dev        # http://localhost:5173
npm run build      # type-check and build to dist/
npm run lint
npm run portugal   # regenerate src/site/sections/portugal-geo.ts from Natural Earth (world-atlas)
```

`public/og-teaser.jpg` (the neutral link-preview image) is a capture of the gate; `qa/` holds the local Playwright
checks used to verify the gate, the reveal, the page and the portal (not committed). `qa/portal.mjs` visits every
area and view of the portal.

Pushing to `main` deploys to GitHub Pages through `.github/workflows/deploy.yml`.
