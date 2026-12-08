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
diário and mensal, RNT and RNTG, the Sines LNG terminal, Carriço storage, REN Portgás, RENTELECOM, PDIRT and PDIRG,
ERSE). Each area names the REN company that owns it and where its figures will come from: the public **Data Hub
REN** API (`servicebus.ren.pt/datahubapi`), **REN's publications**, **official publications** (REN, ERSE, DGEG and
ENTSO-E reports), **open data** (OpenStreetMap, DGT, ICNF, Open-Meteo), or an **illustrative example** where the data
sits in REN's internal systems.

**Visão geral**, the whole **Eletricidade**, **Gás** and **Ativos e território** sections, **Negócios · Internacional** and
**Garantias de Origem**, *Rede e serviços* of **Telecomunicações**, and **Empresa · Finanças**, **Sustentabilidade**, **Pessoas
e segurança**, **Compras e fornecedores** and **Regulação** run on real data (below). The two other Telecomunicações views
(RENTELECOM's clients and the availability of its services) show an **illustrative example**, marked as such on the page:
their data sits in REN's internal systems and REN publishes none of it, so every number and client there is invented. The
example lives only in the portal (`views/telecom/exemplo.ts`): it never reaches Snowflake, the readings or the agent.

## Visão geral: real data, Snowflake ML, Cortex AI and agents

The *Cockpit executivo* (Hoje, Mês, Ano) and *Alertas e decisões* (Em aberto, Histórico) views show REN's own public
figures, processed on Snowflake (`snowflake/`, run in order) and exported to two static files the portal reads:

1. **Load** (`01_setup.sql`, `02_load.sql`): Python procedures fetch the REN Data Hub API (20 daily, monthly and yearly
   endpoints, back to January 2023; the electricity monthly and yearly ones back to 2011 with the `electricity-history`
   scope, and the gas ones back to 2010 with `gas-history`, hour by hour from 2014), the CSV tables of the Data Hub
   site that the API does not give (REN's monthly gas tables and the daily gas peak), ENTSOG's daily flows at REN's
   gas points, MIBGAS's yearly trading and imbalance files, and Open-Meteo temperatures for Lisbon and Porto, through
   an external access integration that allows only those hosts. The API sends no CORS headers, so the browser never
   calls it.
2. **Core** (`03_core.sql`): typed daily, quarter-hourly and monthly tables. Shares of supply follow REN's method
   (each source over renewables, non-renewables and net imports). `REN_CHECKS` compares 16 figures with REN's
   statistics of 2 December 2026 (for example 66 / 12 / 22% for November) and the Mês view shows the result.
3. **Snowflake ML** (`04_ml.sql`): FORECAST models for electricity and conventional gas demand, with temperature
   (degree-days), holidays, the festive season and the day of the week as inputs; a 14-day backtest; ANOMALY_DETECTION
   on consumption; the 2026 year-end projection. Error and interval coverage come from 4-split evaluation.
4. **Agents** (`05_alerts.sql`): five agents, each with a calibrated autonomy (automatic, needs approval, advisory) and
   a guardrail, apply rules to the daily data. Every episode becomes an alert with its evidence, recommended action
   and an Observe → Reason → Decide → Act → Verify trace; episodes that ended record how they closed.
5. **Cortex AI** (`06_ai.sql`): AI_COMPLETE writes the daily, monthly and yearly briefs and each alert's *Porque importa*
   from a JSON of facts; a UDF checks that every number in the text is in the facts and has it rewritten once if not.
   The same step builds the semantic view `REN_INSIGHTS_SV` and the Cortex Agent `REN_INSIGHTS_AGENT`.
6. **Recorded answers** (`07_agent_qa.sql`): the Cortex Agent answers 149 questions, phrased with the data's own dates,
   which the CoWork panel replays per page with the agent's steps and SQL. A static site has no live conversation.
7. **Export** (`08_export.sql`): one JSON document for the Visão geral views, one per Eletricidade, Gás, Ativos e
   território, Internacional, Finanças, Sustentabilidade and Pessoas area and one for CoWork.

`scripts/export.mjs` writes `public/data/visao-geral.json`, `operacao.json`, `mercado.json`, `rede.json`, `gas.json`,
`gnl.json`, `armazenamento.json`, `distribuicao.json`, `gases-renovaveis.json`, `investimento.json`, `ativos.json`,
`territorio.json`, `financas.json`, `internacional.json`, `sustentabilidade.json`, `pessoas.json` and `cowork.json`, then `scripts/check-data.mjs` checks them: the figures against REN's, shares and totals adding up, each
KPI landing on the chart beside it, alerts and their traces complete, every AI text grounded in its facts and written
in European Portuguese, every answer present and free of English working notes. Decisions on alerts are simulated in
the page and kept for the session.

```bash
npm run refresh                  # load the last 10 days, rebuild everything on Snowflake, export and check
SKIP_ML=1 npm run refresh        # keep the trained models (retraining takes about 15 minutes)
EXPORT_ONLY=1 npm run refresh    # only export and check what is already in Snowflake
npm run check-data               # check the two JSON files
```

`snowflake/09_task.sql` runs the same refresh as a task graph every day at 07:00 Lisbon time, reading the scripts
from this repository's `main` branch through a Snowflake Git repository, and logs each run in `AI.REN_REFRESH_LOG`.
Publishing the new JSON is then `EXPORT_ONLY=1 npm run refresh` and a push. The refresh scripts use the Snowflake CLI
connection `SFSEEUROPE-PJOSE_AWS3`; pass another name as the first argument of `scripts/refresh.sh`.

## Eletricidade · Operação do sistema

Four views, each with a Cortex AI reading written from the page's facts (`REN_PAGE_FACTS`, checked like the briefs and
withheld from the export if a number still is not in the facts), recorded CoWork questions and *Explicar* on the charts:

- **Balanço diário**: REN's daily balance, line by line, for any of the last 31 days, computed from the quarter-hourly
  data (`10_eletricidade.sql`): energy, peak and its time, the equivalent day 364 days earlier and the month to date;
  pumped storage, hydro and solar through the day; the daily peak with a Snowflake ML forecast for the next 14 days.
  The *PONTA_PREVISTA* rule opens an alert when the highest forecast peak passes the 95th percentile of the last year.
- **Balanço mensal**: REN's monthly balance for the last 24 months, production by source year by year since 2011,
  pumping and batteries month by month, and each month's peaks.
- **Evolução do consumo**: REN's 12-month variation since 2011, raw and corrected for temperature and working days;
  working-day consumption against temperature, with the GWh per degree-day of each year; the spring working-day profile
  of 2023 against the latest year.
- **Regimes de produção**: installed power by technology since 2011 (batteries as the published total minus the listed
  technologies), REN's utilisation (production ÷ power × hours), and the peak of each balance line beside its power.

`REN_ELEC_CHECKS` compares 25 figures with REN's balance and market pages on every refresh (peaks within 10 MW,
energies exact); the views show the comparison.

## Eletricidade · Mercado e interligações

- **Preços de mercado**: the monthly average in Portugal and Spain since 2011 as REN publishes it, the hours at or
  below zero and at 200 €/MWh or more, the price at each hour of the day by year, and each day's price against the
  renewable share of supply with its least-squares line. The consumption-weighted price is our own measure and says so.
  Before 1 October 2025 the market had hourly periods; the hours count each 15-minute period as 0,25 h after that.
- **Interligações com Espanha**: the commercial capacity in each direction since 2011, the average physical flows at
  each hour of the day, every day's import and export for a year, and the ten lines with their source.
- **Serviços de sistema**: balancing energy activated by product and direction (ERSE, 2024 and 2025), the variable part
  of the upward mFRR reserve by the rule in ERSE's Manual de Procedimentos applied to the quarter-hours as they happened
  (REN applies it to forecasts, which are not public), and the European balancing platforms.

Figures quoted from publications are stored with their wording and link (`11_rede.sql`), and the pages link them.
`10_eletricidade.sql` and `11_rede.sql` (the transmission grid and the published figures) run after `03_core.sql`.

## Eletricidade · Rede de transporte

Built from REN's, ERSE's, DGEG's and ENTSO-E's publications (`11_rede.sql`, parsed from the PDFs; `REN_RNT_CHECKS`
adds up the 75 installations and 340 circuits of the Caracterização da RNT and compares them with its own totals):

- **Linhas e subestações**: the inventory from 2021 to 2025, the largest substations, the longest circuit, and a map
  of the 150, 220 and 400 kV lines and substations as mapped in OpenStreetMap (`scripts/build-rnt-map.mjs` writes
  `public/data/rnt-mapa.json`; © OpenStreetMap contributors, ODbL 1.0), over the Natural Earth outline.
- **Qualidade de serviço**: availability since 2013 against ERSE's 97,5% reference, the TIE and the energy not
  supplied split between REN's own causes and exceptional events, and REN's continuity indicators from 2021.
- **Incidentes**: incidents by origin with the faults per 100 km, the main cause each year in the reports' words, and
  the restoration after the blackout of 28 April 2025, step by step as REN, ERSE and ENTSO-E describe it.
- **Capacidade de receção**: the capacity still attributable by origin, the capacity given to new generation not yet
  connected by installation (generation and UPP/UPAC, the two columns of Annex N), and DGEG's 2026 auction lots.

Where two publications disagree (the number of switching posts, the blackout's TIE, the 2021 incidents), the pages
show both values as published.

## Gás · Gestão do sistema de gás

Four views on the transmission network (`12_gas.sql`, after `03_core.sql`), with a Cortex AI reading, recorded CoWork
questions and *Explicar* on the charts, as on the Eletricidade pages:

- **Balanço diário**: any of the last 45 gas days (05:00 to 05:00): entries from Sines, Spain and Carriço and exits
  to distribution, Spain and Carriço on a map of REN's pipelines as mapped in OpenStreetMap (`scripts/build-gas-map.mjs`
  writes `public/data/gas-mapa.json`; © OpenStreetMap contributors, ODbL 1.0), consumption hour by hour by segment, and
  the use of Sines's and the VIP Ibérico's published capacities.
- **Balanço mensal**: entries and exits month by month, REN's own monthly table, and the supply by origin each year
  since 2010. REN counts Spain in that breakdown as the net import of each day, which we confirmed in 200 of the 203
  months: a month in which Portugal exported every day shows no Spanish supply even if gas came from Spain.
- **Evolução do consumo**: consumption by segment each year since 2010, REN's 12-month variation, REN's record day
  (without the truck-supplied UAG) and record hour, how much a cold working day adds (our regression), the average
  gas day by year, and a Snowflake ML forecast of the conventional segment for 14 days with its backtest.
- **Mercado**: the monthly gas price in Portugal and Spain beside the electricity price, trading in the Portuguese
  zone of MIBGAS by product, and the day's price with the imbalance prices.

## Gás · Terminal de GNL de Sines and Armazenamento subterrâneo

Six views from REN's monthly tables for the terminal and for storage (the only source of the ship and truck counts),
the API's days, REN's network table by year, and figures quoted from the Dados Técnicos, the Relatório Integrado, the
PDIRG proposal and ERSE's quality report and infrastructure bulletin:

- **Navios e descargas**: ships and energy unloaded each year since 2010, the LNG by country of origin, and ERSE's
  unloading and filling times from 2020 to 2025.
- **Existências e regaseificação**: the send-out to the network day by day against the commercial and reception
  capacities, and each year's LNG stock against the range since 2014. The Data Hub's LNG percentage divides by about
  2 666 GWh, a figure we found in no publication; the page says so.
- **Expedição por cisterna**: trucks month by month and year by year, the average load, and the causes of late fillings.
- **Existências** (Carriço): the fill through the year, on 1 November each year and at each month's end. The Data Hub's
  percentage is of the capacity available for commercial purposes (3 570 GWh, ERSE), not of the cavities, which is why
  it can pass 100%; the divisor recovered from the data confirms it.
- **Injeção e extração**: each day's movements against the capacities, and the net of each month and year since 2010.
- **Cavidades do Carriço**: each cavity's capacity (PDIRG), cavities and volume since 2010, and the two cavities
  planned for 2031 to 2035.

## Gás · Distribuição (REN Portgás) and Gases renováveis

Seven views from published documents only: REN's Relatório Integrado 2025, REN Portgás's quality report 2025 and its
PDIRD 2026, ERSE's technical and commercial quality reports for 2025, the 2025 network regulations (Despachos n.º
2791/2025 and n.º 3264/2025), the Regulamento da Qualidade de Serviço and the Plano de Ação para o Biometano.

- **Clientes e consumo**: the 29 concelhos on a map (official boundaries from the DGT's CAOP 2025;
  `scripts/build-portgas-map.mjs` writes `public/data/portgas-mapa.json`), supply points and energy for each concelho
  from the PDIRD's Anexo 1 (which add up to the concession totals) beside the values on portgas.pt, the three segments,
  and REN Portgás among the eleven distribution operators (ERSE).
- **Rede e ligações**: network and service connections 2021 to 2025, what was built in 2025, ruptures, the eleven
  operators' networks and the PDIRD's 128,5 M€ for 2027 to 2031.
- **Contadores e leituras**: ERSE's ranking of the reading frequency (readings within 64 days; the standard is 98%, or
  96% for operators with 15% or more of their meters inside clients' premises), the readings of each quarter, and the
  meters installed in 2025. No smart-meter count is published; the page says so.
- **Emergência e assistência**: emergencies and response times 2021 to 2025, ERSE's ranking of arrivals within 60
  minutes, minutes without gas per client for the four largest operators, the year's largest incident and complaints.
- **Hidrogénio**: the technical limits of the 2025 regulations (10% in transmission, 20% by volume in distribution), the
  certification, the H2 Braga pilot (approved by ERSE on 24 June 2025; no publication found confirms that injection
  has started) and the connection requests.
- **Biometano**: the 0,01% of 2025 (BioGNL delivered to an autonomous unit, not injected into REN's networks), the
  PDIRD's projected injection for eight concelhos, and the biomethane plan's potentials.
- **Qualidade do gás**: Wobbe index and higher heating value at the ten monitored points in 2025 (ERSE) against the
  regulatory limits, and ENTSOG's daily heating value at the entry points, which reproduces ERSE's 2025 range at Sines.

`REN_GAS_CHECKS` compares our figures with REN's monthly tables, its daily table for the gas day, the 2025 Dados
Técnicos, ERSE's figures and the published totals of REN Portgás on every refresh. Figures quoted from the documents
are stored with their wording and page (`REN_GAS_PUBLISHED_FACTS`); where two of them disagree, the pages show both.

REN publishes the gas day later than the electricity day (the gas day ends at 05:00 the day after), so the morning
refresh can have electricity for a day that gas does not have yet. The gas pages, the Cockpit's gas figures and the gas
forecast use the gas day (`DIA_GAS` in `REN_PERIODS`, `REN_ASOF_GAS` in `04_ml.sql`), and check-data accepts a lag of
one day, never more.

## Ativos e território · Investimento e projetos

Four views from published documents only (`snowflake/13_ativos.sql`): REN's Relatórios Integrados 2024 and 2025 and its
9M26 results report, the proposals of PDIRT-E 2025-2034 and PDIRG 2026-2035 with ERSE's public-consultation documents
and opinions (consultas públicas n.º 128 and n.º 132), DGEG's page on the network plans, and APA's environmental-impact
database (SIAIA, read on 6 December 2026).

- **Investimento realizado**: investment and transfers to the asset base by segment, 2023 to 2025 and January to
  September of 2025 and 2026 (the Relatórios Integrados and the 9M26 annex table), the strategic plan's yearly targets
  against 2025's organic investment, electricity investment by type of project and the largest projects that entered
  service.
- **PDIRT · eletricidade**: the proposal's 1 691,5 M€ (base and complementary projects in each five years), the thirteen
  complementary projects from their sheets in Anexo 8 (at direct external costs; the Viana do Castelo free zone is a
  range), the investment to be made in 2025-2029 including earlier plans, ERSE's opinion and the Sines works approved
  outside the plan in August 2024.
- **PDIRG · gás**: the proposal's four blocks (472,7 M€), the 163,2 M€ proposed for approval in 2026-2030 by
  infrastructure against ERSE's scenario (92,7 M€), and the last plan approved.
- **Licenciamento ambiental**: the 137 SIAIA cases with a REN Group company as proponent since 1995, the decisions of
  each year by outcome, the days from the end of the public consultation to the decision since 2019 (our calculation,
  from the cases with both dates), and the cases since 2023, each linked to its SIAIA page.

Neither proposal is approved: DGEG lists PDIRT-E 2021 and PDIRGN 2017 as the plans in force, and the pages say so.
Plan totals are at total costs (direct external costs plus overheads); the complementary projects' sheets are at direct
external costs, and the chart says so. `REN_ATIVOS_CHECKS` checks that the segments add up to the published totals,
that each plan's blocks, five-year periods and project sheets add up to ERSE's totals, and that SIAIA's favourable
decisions each year match the Relatório Integrado. Figures are stored with their wording and page
(`REN_ATIVOS_PUBLISHED_FACTS`); where two documents disagree, the pages show both.

## Ativos e território · Gestão de ativos

Three views from published documents only: the Caracterização da RNT of 31 December 2025, REN's and ERSE's
quality-of-service reports for 2025, the Relatórios Integrados 2024 and 2025, and the PDIRG 2026-2035 proposal.

- **Idade e renovação**: the RNT's 217 power transformers by decade of manufacture (Anexo D; each unit is matched to its
  substation, whose transformation MVA in Anexo A it adds up to), the substations by decade in service, the gas
  network's age (mostly in service since 1997), the renewal investment of 2025, and the PDIRG's 28 end-of-life
  programmes and eight specific interventions (a proposal). Ages and counts by decade are our calculations.
- **Falhas e manutenção**: Quadro B's failure rates of lines, substations, transformers and breakers, 2025 against 2024,
  ERSE's hours of unavailability in each quarter of 2025, insulator cleaning, and the gas maintenance REN describes
  (integrity programmes, LDAR campaigns, REN Portgás's leak and coating surveys). REN does not publish condition indices,
  maintenance-plan compliance, work orders or km inspected by drone, and the page says so.
- **Vegetação e servidões**: the area where REN managed vegetation in 2024 and 2025, the afforestation of servitude
  strips since 2010 against the 5 000 ha target, the species planted, the 45 m servitude strip and the PDIRG's
  vegetation budget.

`REN_ATIVOS_CHECKS` checks the transformers against ERSE's count, the published 40 849 MVA and each substation's Anexo A
total, recomputes ERSE's quarterly availability from the hours and Quadro B's changes from its rates, and adds up the
leak survey and the vegetation areas. Where the quality-of-service report and the Caracterização differ (defects per
100 km, planned interruptions), or the PDIRG's table and text disagree on a period, the pages show both.

## Ativos e território · Território e resiliência

Three views on open geographic data, measured on Snowflake beside what REN publishes. `02_load.sql` fetches, through
the same external access integration, OpenStreetMap's 150, 220 and 400 kV lines, gas pipelines and substations in
Portugal (Overpass API, ODbL), DGT's ZEC, ZPE and protected areas (OGC API, CC BY 4.0), ICNF's burnt areas of every
year from 2009 to 2025 (WFS), and Open-Meteo's daily maximum gust and temperature since 2016 at the 99 RNT substations
mapped in OpenStreetMap (CC BY 4.0). `13_ativos.sql` measures lengths and areas in PT-TM06 (EPSG:3763). The loads run
once, not in the daily refresh, which recomputes from them:

```sql
call REN_INSIGHTS.RAW.REN_LOAD_OPEN_GEO('osm_linhas');   -- also osm_gasodutos, osm_subestacoes, dgt_zec, dgt_zpe,
                                                         -- dgt_areas_protegidas and icnf_2009 to icnf_2025
call REN_INSIGHTS.RAW.REN_LOAD_WEATHER_POINTS('2016-01-01', '2026-11-30');
```

- **Áreas protegidas**: REN's figures (4 767 ha of servitude strips and property in SNAC areas, 1 584,5 km of lines and
  pipelines in sensitive areas, the white storks on its towers) beside our calculation of the network inside ZEC, ZPE
  and protected areas: 1 002,3 km of lines and 143,4 km of pipelines, each stretch counted once however many areas
  overlap, and the areas with most network.
- **Incêndios rurais**: the fuel-management strips that Decreto-Lei n.º 82/2021 (art. 49.º) asks for, 10 m on each side
  of a line's outer conductors and 7 m on each side of a pipeline's axis (a lower estimate, measured from the axis), and
  the network inside each year's burnt areas since 2009. Burnt areas show where to look, not km damaged.
- **Tempestades e clima**: storm Kristin as REN reported it on 29 January and 10 February 2026, the gusts at each
  substation on 28 January, each year's days with a gust of 100 km/h or more and with 40 °C or more, and REN's
  emergency plan. The gusts come from a modelled reanalysis, not from REN's instruments, and the page says so.

`REN_ATIVOS_CHECKS` compares the OpenStreetMap pipelines with REN's 1 375 km (within 3%) and the mapped lines' circuit km
with the RNT's 9 895 km (within 6%), each year's burnt geometries with the area ICNF publishes (within 0,5%), and the
weather points with the mapped substations. Where REN's two Kristin releases disagree (61 or 101 towers, the night of
the 27th or of the 28th), the page shows both. `scripts/build-territorio-map.mjs` writes `public/data/territorio-mapa.json`
(the areas, the burnt areas of 2017 and 2025 and REN's pipelines, projected like the RNT map, with the projection so the
gusts are placed from each substation's coordinates); a substation without a name in OpenStreetMap shows its kind and
its OSM number.

## Negócios · Internacional and Empresa · Finanças

Six views from REN's reports only (`snowflake/14_empresa.sql`, the task `REN_REFRESH_EMPRESA`): the Relatórios Integrados
2024 and 2025, the 9M26 results report and the press release of 11 November 2026. Every figure is in
`REN_EMP_PUBLISHED_FACTS` with its quote and where it is (the PDF page, or the ren.pt news item). The three figures that
split the liquidity come from a footnote of the 9M26 report that is printed on the page but missing from the PDF's text
layer: they were read on the rendered page, as the SQL file notes.

- **Resultados**: EBITDA, net profit and recurring net profit of 2023 to 2025 (as the Relatório Integrado 2025 restates
  them), the bridge from 2024's net profit to 2025's with the changes REN gives, and January to September of 2026 by
  business.
- **Base de ativos regulada**: the average RAB of each business and its base return, January to September 2025 and 2026,
  beside the 10-year Treasury yield; the Group's RAB since 2023; and the domestic EBITDA of 2025 line by line (asset
  revenues, totex, opex, construction).
- **Dívida e financiamento**: the net debt bridge from December 2025 to September 2026, the adjusted gross debt by year of
  maturity beside the liquidity, the average cost of debt since 2016, and the three credit ratings.
- **Transemel · Chile**: the four acquisitions in Chile, the international EBITDA line by line, Transemel and Tensa from
  January to September, and the seven concessions awarded since 2022.
- **Electrogas · Chile**: the shareholders, the gas carried, and what the 42,5% stake brings REN (its share of the result
  and the dividends, 2023 to 2025).
- **Cahora Bassa · Moçambique**: the plant's production in 2024 and 2025 and why it fell, the fair value of the 7,5% stake
  and its dividends, and the shareholders.

`REN_EMP_CHECKS` adds up the bridges, the businesses' RAB and the EBITDA lines against the published totals, recomputes
the published changes, checks the debt maturities and the liquidity (1 165 + 80 + 29 = 1 274 M€), and checks that REN's
share of Electrogas is 42,5% of its net profit in each year. Where the notes to the accounts name the 2025 Electrogas
dividends differently (with or without OMIP), the page shows both. Capital expenditure stays in *Investimento e
projetos*, not here.

## Empresa · Sustentabilidade and Pessoas e segurança

Seven more views from the same reports (`14_empresa.sql`): the sustainability statement of the Relatório Integrado 2025
and its commitments table, the ESG table of the 9M26 results report, and the 2024 report for the 2022 water base.

- **Emissões**: scopes 1, 2 (market-based, with and without Guarantees of Origin) and 3 from 2023 to 2025, against the
  2030 targets and their base years.
- **Metano e SF6**: methane from the gas infrastructures by company, SF6 and its leak rate, and the OGMP 2.0 reporting
  level.
- **Energia e água**: energy with and without the losses in the electricity network (the 2030 commitment excludes them),
  the renewable share, self-consumption, the fleet and water.
- **Indicadores ESG**: the 2025 ratings (S&P Global CSA, CDP, MSCI, ISS), the EU Taxonomy and the fifteen commitments
  with the progress REN publishes.
- **Colaboradores**, **Formação e talento** and **Segurança no trabalho**: headcount by gender and country, turnover and
  age; training hours, the average per employee, the areas and the trainees; the frequency and severity indices, the
  2025 accident table and absenteeism.

`REN_EMP_CHECKS` adds 48 checks for these pages: the scopes and the companies against the published totals, men and women
and the hires and exits against the headcount, the severity index recomputed from the accident table, and the Taxonomy
shares from the euro amounts. The reports disagree with themselves in six places, and the pages show both values: the
methane target (-30% in the commitment, half the base in the table), the 2025 fall in total emissions (2 418 t in the
text, 2 148 t by the table), the 2024 grid emission factor (52 or 51 g/kWh), the 2025 training hours (53 340 by gender,
56 340 by area), the frequency index (the charts do not follow from the accident table) and the September 2026 headcount
(822 in the ESG table, 795 in the domestic personnel costs). The safety indices, the training investment per employee
and a few table cells were read on the rendered pages, as the SQL file notes.

## Negócios · Garantias de Origem, Telecomunicações, Compras e Regulação

Ten more views (`14_empresa.sql`), from REN's own publications and the official ones:

- **Garantias de Origem** (*Emissão*, *Transferências*, *Cancelamentos*): REN is the issuing body (EEGO). The pages read
  the EEGO's monthly statistics workbook (the November 2026 edition, from eego.ren.pt; 1 GO = 1 MWh): issuance by
  technology and by month of production, imports and exports, transfers to the DGEG, to the last-resort supplier (CUR) and
  between accounts, cancellations and expired guarantees, 2024 to November 2026. The ENSE's audit of the EEGO adds the
  registered entities, the import origins and the DGEG auctions, the Relatório Integrado 2025 the auctions since July 2021,
  and the AIB's residual mix the share of consumption without guarantees of origin. The workbook has no pages: each figure
  quotes its sheet and the cells it sums.
- **Telecomunicações · Rede e serviços**: RENTELECOM's fibre, data centres, the 2025 revenue split by market and the change
  of each service, which the Relatório Integrado 2025 gives without euro amounts.
- **Compras e fornecedores** (*Despesa*, *Fornecedores*): purchasing volumes of the group and of its purchasing department,
  awarded processes, payment time, local suppliers, qualified suppliers by level and the SBTi share, 2023 to 2025.
- **Regulação** (*Proveitos permitidos*, *Tarifas*): ERSE's allowed revenues for each REN activity (electricity 2026, gas year
  2026-2027) and the changes in the tariffs of REN's infrastructures and in the access tariffs.

- **Compras e fornecedores · Contratos**: the contracts that seven REN companies published on BASE, the public contracts
  portal, celebrated since January 2024 (175 to 4 December 2026) (IMPIC's open data, checked row by row against BASE's own export),
  by company and procedure, with the ones that end first. BASE publishes no end date for REN's contracts, so the end is the
  celebration date plus the execution period, our calculation; the value is the original contract price. The page links each
  contract to BASE. Its object and supplier are printed as BASE publishes them: they may name a technology vendor, which the
  portal otherwise never does, so the QA's vendor sweep skips those cells (marked `data-verbatim`) and nothing else.
- **Regulação · Reporte à ERSE**: the 20 main recurring obligations of REN's regulated companies to report to ERSE (and to
  DGEG for the network plans), each with the deadline as the regulation or decree-law writes it and its page, the next
  deadline (our calculation) and what is published about the last delivery: a dated delivery or proposal for 5, ERSE using
  or analysing the information, or REN publishing it, for 9, and nothing public for 6, which does not mean they were missed.

Two of these sources are reloaded every night, at the end of `14_empresa.sql` (which first loads the snapshot the pages were
built on, so a site that does not answer leaves the pages as they were):

- `REN_LOAD_EEGO()` fetches the latest monthly workbook from eego.ren.pt (an OutSystems site whose module and API versions it
  reads from the site's own scripts) and rebuilds the flows, the technologies, the edition (`REN_GO_EDICAO`) and the `GO_EEGO_`
  facts. The Garantias de Origem pages, their facts, readings and questions follow the edition: the edition's year and the
  two before it, the latest running to the last month covered.
- `REN_LOAD_BASE()` reads each REN company's contracts from BASE's search and adds the details of any it does not have yet.

`REN_EMP_CHECKS` adds 23 checks: the technologies against the issuance of each year, the workbook's exports, imports and
transfers against the ENSE's audit, the markets and supplier levels against 100%, the electricity activities against REN's
total, and the published changes recomputed. The ENSE and the workbook disagree on the 2025 issuance (31,9 million against
34,79 by date of issue) and cancellations (11,1 against 17,06 million, our sum), and the pages show both.

## Content and sources

All text and figures of the story page live in `src/site/content.ts`. REN figures come from ren.pt (O que fazemos;
9M2026 results, 11 Nov 2026; consumption statistics, 3 Dec 2026; energy transition) and are cited on the page. The
story page's CoWork examples are illustrative and use made-up data, which the page says; the portal's CoWork panel
replays real answers from the Cortex Agent. The map links are illustrative, not REN's real network.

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
area and view of the portal; `qa/visao.mjs` checks the Visão geral views against the exported data (charts drawn,
KPIs, alert decisions, the CoWork panel) on desktop, dark theme and phone; `qa/eletricidade.mjs` does the same for the
Eletricidade, Gás, Ativos e território, Internacional, Finanças, Sustentabilidade and Pessoas views, steps through earlier days, plays every *Explicar*, and fails if an indicator or chart
title repeats one shown on the Cockpit or on another page.

Pushing to `main` deploys to GitHub Pages through `.github/workflows/deploy.yml`.
