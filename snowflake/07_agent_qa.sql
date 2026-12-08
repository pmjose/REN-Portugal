-- REN_INSIGHTS.AI, part 3: the CoWork question bank, answered by the real Cortex Agent REN_INSIGHTS_AGENT.
-- Questions are written with the dates of the data being shown, so a recorded answer always matches the page beside it.
-- ROUTE is the portal page the question belongs to; CHART links a question to the chart whose «Explicar» opens it.
-- Run from the repo root: snow sql -c SFSEEUROPE-PJOSE_AWS3 --enable-templating NONE -f snowflake/07_agent_qa.sql
use database REN_INSIGHTS;
use schema AI;
use warehouse REN_WH;

create or replace table REN_AGENT_QUESTIONS as
with f as (select FACTS from REN_FACTS where SCOPE = 'hoje'),
p as (select * from REN_PERIODS),
d as (
  select REN_DIA((select DIA from p)) DIA, REN_DIA((select DIA_GAS from p)) DIA_GAS, REN_DIA((select DIA_PRECOS from p)) DIA_PRECOS,
    REN_DIA(dateadd(day, 1, (select DIA from p))) D1, REN_DIA(dateadd(day, 7, (select DIA from p))) D7,
    get(['janeiro','fevereiro','março','abril','maio','junho','julho','agosto','setembro','outubro','novembro','dezembro'], month((select MES from p)) - 1)::string MES,
    year((select MES from p)) ANO, year((select MES from p)) - 1 ANO1,
    REN_MES_TEXTO((select MES from p)) MES_TEXTO, REN_MES_TEXTO(dateadd(year, -1, (select MES from p))) MES1_TEXTO
),
-- The years of the Garantias de Origem questions follow the latest edition of the EEGO's statistics.
g as (select ANO, iff(MES = 12, 'em ' || ANO, 'de janeiro a ' || MES_NOME || ' de ' || ANO) ATUAL from CORE.REN_GO_EDICAO)
select ROUTE, ORD, CHART, QUESTION from (
  select 'inicio' ROUTE, 1 ORD, null::string CHART, 'Resume o estado do sistema elétrico' || iff(DIA = DIA_GAS, ' e do gás a ' || DIA, ' a ' || DIA || ' e do gás a ' || DIA_GAS) || ' em quatro números.' QUESTION from d
  union all select 'inicio', 2, null, 'Qual é o erro de previsão dos modelos Snowflake ML em uso e com quantos dias foram treinados?' from d
  union all select 'cockpit/hoje', 1, 'mix', 'Qual foi a quota renovável no abastecimento a ' || DIA || ' e que fontes a asseguraram?' from d
  union all select 'cockpit/hoje', 2, 'precos', 'Como compara o preço médio do mercado diário para ' || DIA_PRECOS || ' com a média dos 30 dias anteriores?' from d
  union all select 'cockpit/hoje', 3, 'previsao', 'Qual é o consumo de eletricidade previsto entre ' || D1 || ' e ' || D7 || ' e em que dia é o pico?' from d
  union all select 'cockpit/hoje', 4, 'gas', 'Quantos dias de cobertura tinha o GNL em Sines a ' || DIA_GAS || ' e quanto trouxe a última descarga de navios?' from d
  union all select 'cockpit/mes', 1, 'mix-mes', 'Qual foi a quota renovável no abastecimento em ' || MES || ' de ' || ANO || ' e como compara com ' || MES || ' de ' || ANO1 || '?' from d
  union all select 'cockpit/mes', 2, null, 'Que fonte renovável mais cresceu em ' || MES || ' de ' || ANO || ' face a ' || MES || ' de ' || ANO1 || '?' from d
  union all select 'cockpit/mes', 3, 'precos-mes', 'Qual foi o preço médio do mercado diário em ' || MES || ' de ' || ANO || ' e em que percentagem do tempo houve separação de mercado com Espanha?' from d
  union all select 'cockpit/mes', 4, 'gas-mes', 'Quanto variou o consumo de gás para produção de eletricidade em ' || MES || ' de ' || ANO || ' face ao mesmo mês do ano anterior?' from d
  union all select 'cockpit/ano', 1, 'projecao', ANO || ' vai ser o ano de maior consumo de eletricidade de sempre?' from d
  union all select 'cockpit/ano', 2, 'potencia', 'Quanta potência solar foi instalada entre ' || MES || ' de ' || ANO1 || ' e ' || MES || ' de ' || ANO || '?' from d
  union all select 'cockpit/ano', 3, 'renovavel-ano', 'Quais foram os meses de ' || ANO || ' com maior quota renovável no abastecimento?' from d
  union all select 'cockpit/ano', 4, null, 'Qual foi o peso do saldo importador no abastecimento de janeiro a ' || MES || ' de ' || ANO || '?' from d
  union all select 'alertas/abertos', 1, null, 'Que alertas estão em aberto e qual é o mais grave?' from d
  union all select 'alertas/abertos', 2, null, 'Porque é que o Agente de Mercado tem um alerta de preço elevado em aberto?' from d
  union all select 'alertas/abertos', 3, null, 'Quanto produziu a eólica por dia no episódio de eólica fraca em aberto e quanto pesou o saldo importador?' from d
  union all select 'alertas/historico', 1, null, 'Quantos alertas foram encerrados nos últimos 90 dias, por agente?' from d
  union all select 'alertas/historico', 2, null, 'Como foram encerrados os alertas de cobertura de GNL em Sines?' from d
  union all select 'alertas/historico', 3, null, 'Qual foi o episódio de preço elevado mais longo dos últimos 90 dias?' from d
  -- Eletricidade · Operação do sistema
  union all select 'operacao-eletrica/balanco-diario', 1, 'balanco-dia', 'Qual foi a ponta de consumo a ' || DIA || ', a que horas, e quanto pesou a bombagem nesse dia?' from d
  union all select 'operacao-eletrica/balanco-diario', 2, 'flexibilidade', 'A que horas bombearam as centrais hidroelétricas a ' || DIA || ' e quanto produziram por bombagem?' from d
  union all select 'operacao-eletrica/balanco-diario', 3, 'ponta-prevista', 'Qual é a maior ponta de consumo prevista para os próximos 14 dias e como compara com a ponta histórica?' from d
  union all select 'operacao-eletrica/balanco-mensal', 1, 'balanco-mes', 'Qual foi a ponta de consumo em ' || MES_TEXTO || ' e como variou a produção renovável face a ' || MES1_TEXTO || '?' from d
  union all select 'operacao-eletrica/balanco-mensal', 2, 'historico', 'Em que mês a produção a carvão foi a maior desde 2011 e quando terminou?' from d
  union all select 'operacao-eletrica/balanco-mensal', 3, 'armazenamento', 'Quanta energia consumiu a bombagem em ' || MES_TEXTO || ' e quanto devolveu à rede?' from d
  union all select 'operacao-eletrica/consumo', 1, 'evolucao', 'Qual é a variação do consumo nos últimos 12 meses até ' || MES_TEXTO || ', em bruto e corrigida de temperatura e dias úteis?' from d
  union all select 'operacao-eletrica/consumo', 2, 'temperatura', 'Quanto aumenta o consumo de um dia útil por cada grau-dia de aquecimento em ' || ANO || ' e em 2023?' from d
  union all select 'operacao-eletrica/consumo', 3, 'perfil', 'Como mudou o consumo das 13h00 e das 21h00 nos dias úteis de primavera entre 2023 e ' || ANO || '?' from d
  union all select 'operacao-eletrica/regimes', 1, 'potencia-historico', 'Quanta potência solar e eólica estava instalada em janeiro de 2011 e em ' || MES_TEXTO || '?' from d
  union all select 'operacao-eletrica/regimes', 2, 'utilizacao', 'Qual foi a utilização da potência eólica e solar em ' || MES_TEXTO || ' e no melhor mês de ' || ANO || '?' from d
  union all select 'operacao-eletrica/regimes', 3, null, 'Quais são as pontas históricas de produção solar e eólica e em que dias aconteceram?' from d
  -- Eletricidade · Mercado e interligações
  union all select 'mercado-eletrico/precos', 1, 'precos-historico', 'Qual foi o preço médio do mercado diário em ' || MES_TEXTO || ' e quanto foi ponderado pelo consumo?' from d
  union all select 'mercado-eletrico/precos', 2, 'precos-nulos', 'Quantas horas de preço nulo ou negativo houve em ' || ANO || ' até ' || MES_TEXTO || ', face ao mesmo período de ' || ANO1 || '?' from d
  union all select 'mercado-eletrico/precos', 3, 'perfil-precos', 'A que hora do dia foi a eletricidade mais barata e mais cara em ' || ANO || '?' from d
  union all select 'mercado-eletrico/interligacoes', 1, 'capacidade', 'Qual foi a capacidade comercial de importação em ' || MES_TEXTO || ' e qual foi o mês com menos capacidade desde 2023?' from d
  union all select 'mercado-eletrico/interligacoes', 2, 'perfil-trocas', 'A que horas Portugal importa mais e a que horas exporta, em média, em ' || ANO || '?' from d
  union all select 'mercado-eletrico/interligacoes', 3, null, 'Quantas linhas de interligação ligam Portugal a Espanha e qual foi a última a entrar em serviço?' from d
  union all select 'mercado-eletrico/servicos-sistema', 1, 'regulacao', 'Quanta energia de regulação mFRR foi ativada em 2025, a subir e a descer, e a que preço médio?' from d
  union all select 'mercado-eletrico/servicos-sistema', 2, null, 'Como variou o custo dos serviços de sistema entre 2024 e 2025?' from d
  -- Eletricidade · Rede de transporte
  union all select 'rede-transporte/ativos', 1, 'inventario', 'Quantos km de linhas e quantas subestações tinha a RNT no fim de 2025 e quanto cresceu desde 2021?' from d
  union all select 'rede-transporte/ativos', 2, 'subestacoes', 'Qual é a subestação da RNT com mais potência de transformação e qual é a mais antiga?' from d
  union all select 'rede-transporte/qualidade', 1, 'tie', 'Qual foi o TIE da RNT em 2025 e quanto dele foi causado pela própria REN?' from d
  union all select 'rede-transporte/qualidade', 2, 'disponibilidade', 'Como evoluiu a taxa combinada de disponibilidade da RNT entre 2021 e 2025, face à referência de 97,5%?' from d
  union all select 'rede-transporte/incidentes', 1, 'incidentes', 'Quantos incidentes com impacto na RNT houve em 2025 e qual foi a principal origem?' from d
  union all select 'rede-transporte/incidentes', 2, 'apagao', 'Como decorreu a reposição do sistema português depois do apagão de 28 de abril de 2025?' from d
  union all select 'rede-transporte/capacidade', 1, 'atribuivel', 'Quanta capacidade de injeção na RNT ainda pode ser atribuída e de onde vem?' from d
  union all select 'rede-transporte/capacidade', 2, 'comprometida', 'Que instalações da RNT têm mais capacidade comprometida com nova produção que ainda não está ligada?' from d
  -- Gás · Gestão do sistema de gás
  union all select 'sistema-gas/balanco-diario', 1, 'entradas-saidas', 'De onde veio o gás que entrou na rede de transporte a ' || DIA_GAS || ' e para onde saiu?' from d
  union all select 'sistema-gas/balanco-diario', 2, 'horas-gas', 'A que hora foi o maior consumo de gás a ' || DIA_GAS || ' e quanto pesou a produção de eletricidade nessa hora?' from d
  union all select 'sistema-gas/balanco-mensal', 1, 'balanco-gas-mes', 'Quanto gás saiu para Espanha em ' || MES_TEXTO || ' e como compara com ' || MES1_TEXTO || '?' from d
  union all select 'sistema-gas/balanco-mensal', 2, 'origem-gas', 'Qual foi a origem do aprovisionamento de gás em ' || MES_TEXTO || ' e quanto pesou Espanha em janeiro de 2010?' from d
  union all select 'sistema-gas/consumo', 1, 'anual-gas', 'Qual foi o ano de maior consumo de gás desde 2010 e quanto se consumiu em 2025?' from d
  union all select 'sistema-gas/consumo', 2, 'temperatura-gas', 'Quanto aumenta o consumo de gás convencional de um dia útil por cada grau-dia de aquecimento em ' || ANO || ' e em 2010?' from d
  union all select 'sistema-gas/consumo', 3, 'previsao-gas', 'Qual é o consumo de gás convencional previsto para os próximos 14 dias e em que dia é o maior?' from d
  union all select 'sistema-gas/mercado', 1, 'precos-gas', 'Qual foi o preço médio do gás em Portugal em ' || MES_TEXTO || ' e como compara com o preço da eletricidade?' from d
  union all select 'sistema-gas/mercado', 2, 'volumes-gas', 'Quanto gás foi negociado na zona portuguesa do MIBGAS de janeiro a ' || MES_TEXTO || ', face ao mesmo período de ' || ANO1 || '?' from d
  -- Gás · Terminal de GNL de Sines
  union all select 'terminal-gnl/navios', 1, 'navios-gnl', 'Quantos navios descarregaram em Sines de janeiro a ' || MES_TEXTO || ' e quanta energia trouxeram, face ao mesmo período de ' || ANO1 || '?' from d
  union all select 'terminal-gnl/navios', 2, 'origem-gnl', 'De que países veio o GNL descarregado em Sines em ' || ANO || ' e qual foi a principal origem?' from d
  union all select 'terminal-gnl/existencias', 1, 'emissao-gnl', 'Qual foi a maior emissão diária do terminal de Sines para a rede em ' || ANO || ' e como compara com a capacidade disponível para fins comerciais?' from d
  union all select 'terminal-gnl/existencias', 2, 'existencias-gnl', 'Quais foram as existências mínima e máxima de GNL em Sines em ' || ANO || ', em GWh?' from d
  union all select 'terminal-gnl/cisternas', 1, 'cisternas', 'Quantas cisternas de GNL foram carregadas em Sines de janeiro a ' || MES_TEXTO || ' e quanta energia levaram?' from d
  union all select 'terminal-gnl/cisternas', 2, 'cisternas-ano', 'Em que ano desde 2010 saíram mais cisternas de Sines e quantas saíram em 2025?' from d
  -- Gás · Armazenamento subterrâneo do Carriço
  union all select 'armazenamento/existencias', 1, 'enchimento', 'Qual era o enchimento do Carriço a 1 de novembro de ' || ANO || ' e porque é que a percentagem pode passar de 100%?' from d
  union all select 'armazenamento/existencias', 2, 'existencias-arm', 'Quanto gás estava armazenado no Carriço no fim de ' || MES_TEXTO || ' e no fim de ' || MES1_TEXTO || '?' from d
  union all select 'armazenamento/injecao-extracao', 1, 'movimentos-arm', 'Quanto gás foi injetado no Carriço e quanto foi extraído de janeiro a ' || MES_TEXTO || ', face ao mesmo período de ' || ANO1 || '?' from d
  union all select 'armazenamento/injecao-extracao', 2, 'saldo-arm', 'Qual foi o dia de maior extração do Carriço em ' || ANO || ' e como compara com a capacidade de extração?' from d
  union all select 'armazenamento/cavidades', 1, 'cavidades', 'Qual é a maior cavidade do Carriço e quanto gás armazenam as seis no total?' from d
  union all select 'armazenamento/cavidades', 2, 'cavidades-historia', 'Quando passou o Carriço de três para seis cavidades e o que está previsto a seguir?' from d
  -- Gás · Distribuição (REN Portgás), from the 2025 publications
  union all select 'distribuicao/clientes', 1, 'mapa-concelhos', 'Quais são os concelhos da REN Portgás com mais pontos de abastecimento e com mais energia veiculada em 2025?' from d
  union all select 'distribuicao/clientes', 2, 'operadores', 'Que peso tem a REN Portgás nos pontos de entrega dos operadores de distribuição de gás em 2025?' from d
  union all select 'distribuicao/rede', 1, 'rede-anos', 'Quantos km de rede e quantos ramais tinha a REN Portgás no fim de 2025, e quanto construiu nesse ano?' from d
  union all select 'distribuicao/rede', 2, 'roturas', 'Quantas roturas teve a rede da REN Portgás em 2025, por 1 000 km, face aos anos anteriores?' from d
  union all select 'distribuicao/contadores', 1, 'leituras-ranking', 'Que percentagem das leituras da REN Portgás foi feita até 64 dias depois da anterior em 2025, face ao padrão da ERSE?' from d
  union all select 'distribuicao/contadores', 2, 'leituras-trimestres', 'Quantas leituras fez a REN Portgás em 2025 e quantas foram comunicadas pelos clientes?' from d
  union all select 'distribuicao/emergencia', 1, 'emergencias-anos', 'Quantas emergências teve a REN Portgás em 2025 e qual foi o tempo médio de resposta, face a 2024?' from d
  union all select 'distribuicao/emergencia', 2, 'continuidade', 'Quantos minutos sem gás teve em média cada cliente da REN Portgás em 2025, face aos outros grandes operadores?' from d
  -- Gás · Gases renováveis
  union all select 'gases-renovaveis/hidrogenio', 1, 'limites-h2', 'Que limites de hidrogénio fixam os regulamentos de 2025 para as redes de transporte e de distribuição?' from d
  union all select 'gases-renovaveis/hidrogenio', 2, 'pedidos', 'Quantos pedidos de pronúncia sobre projetos de hidrogénio e de biometano recebeu a rede de transporte em 2025?' from d
  union all select 'gases-renovaveis/biometano', 1, 'biometano-concelhos', 'Em que concelhos da REN Portgás o PDIRD 2026 projeta mais injeção de gases renováveis?' from d
  union all select 'gases-renovaveis/biometano', 2, 'plano-biometano', 'Que potencial de biometano prevê o Plano de Ação para o Biometano para 2030 e 2040?' from d
  union all select 'gases-renovaveis/qualidade', 1, 'wobbe', 'Os valores do índice de Wobbe na rede de transporte em 2025 cumpriram os limites regulamentares?' from d
  union all select 'gases-renovaveis/qualidade', 2, 'pcs-diario', 'Como variou o poder calorífico do gás em Sines nos últimos 365 dias até ' || DIA_GAS || '?' from d
  union all select 'investimento/realizado', 1, 'investimento-segmentos', 'Quanto investiu o Grupo REN em 2025, por segmento, e como compara com 2023 e 2024?' from d
  union all select 'investimento/realizado', 2, 'investimento-9m', 'Quanto investiu a REN de janeiro a setembro de 2026, face ao mesmo período de 2025, e porque desceu?' from d
  union all select 'investimento/pdirt', 1, 'pdirt-quinquenios', 'Quanto investimento propõe a REN no PDIRT 2025-2034 e como se reparte entre projetos base e complementares em cada quinquénio?' from d
  union all select 'investimento/pdirt', 2, 'pdirt-complementares', 'Quais são os maiores projetos complementares da proposta de PDIRT 2025-2034 e o que os motiva?' from d
  union all select 'investimento/pdirg', 1, 'pdirg-blocos', 'Quanto investimento propõe a REN Gasodutos no PDIRG 2026-2035 e em que blocos se divide?' from d
  union all select 'investimento/pdirg', 2, 'pdirg-erse', 'Quanto propôs a REN Gasodutos para 2026-2030 no PDIRG e quanto considera a ERSE no seu cenário?' from d
  union all select 'investimento/licenciamento', 1, 'aia-anos', 'Quantas decisões de avaliação de impacte ambiental tiveram os projetos da REN em cada ano desde 2019, e com que sentido?' from d
  union all select 'investimento/licenciamento', 2, 'aia-prazos', 'Quanto tempo passou entre o fim da consulta pública e a decisão nos processos de avaliação ambiental da REN desde 2019?' from d
  -- Ativos e território · Gestão de ativos, from the 2025 publications and the PDIRG proposal
  union all select 'ativos/idade', 1, 'trf-decadas', 'Em que décadas foram fabricados os transformadores de potência da RNT e qual é o mais antigo?' from d
  union all select 'ativos/idade', 2, 'fim-de-vida', 'Que programas de gestão de ativos em fim de vida útil propõe o PDIRG 2026-2035 e com que regra?' from d
  union all select 'ativos/falhas', 1, 'fiabilidade', 'Como evoluíram as taxas de falhas dos equipamentos da RNT entre 2024 e 2025?' from d
  union all select 'ativos/falhas', 2, 'fugas', 'Quantas fugas encontrou a REN Portgás na pesquisa de 2025 e quanta rede percorreu?' from d
  union all select 'ativos/vegetacao', 1, 'vegetacao-anos', 'Em quantos hectares fez a REN gestão da vegetação em 2025 e como compara com 2024?' from d
  union all select 'ativos/vegetacao', 2, 'arborizacao', 'Quanto arborizou a REN nas faixas de servidão desde 2010 e com que espécies em 2025?' from d
  -- Ativos e território · Território e resiliência, from REN's publications and our calculations on open data
  union all select 'territorio/areas-protegidas', 1, 'classificadas', 'Quantos km de linhas e de gasodutos da REN estão em áreas classificadas, segundo a REN e pelos nossos cálculos?' from d
  union all select 'territorio/areas-protegidas', 2, 'cegonhas', 'Quantos ninhos de cegonha-branca havia nos apoios da REN em 2025 e como evoluiu a taxa de acidentes?' from d
  union all select 'territorio/incendios', 1, 'ardidas-anos', 'Em que anos desde 2009 houve mais rede da REN dentro das áreas ardidas, e quanta em 2025?' from d
  union all select 'territorio/incendios', 2, 'faixas', 'Que faixas de gestão de combustível exige a lei junto às linhas e aos gasodutos da REN, e que área representam?' from d
  union all select 'territorio/clima', 1, 'kristin', 'Que danos causou a depressão Kristin na rede da REN e que rajadas houve nas subestações?' from d
  union all select 'territorio/clima', 2, 'clima-anos', 'Em que anos desde 2016 houve mais dias com rajadas de 100 km/h ou mais e com 40 °C ou mais nas subestações da REN?' from d
  -- Empresa · Finanças and Negócios · Internacional, from the Relatórios Integrados and the 9M26 results report
  union all select 'financas/resultados', 1, 'resultados-anos', 'Como evoluíram o EBITDA, o resultado líquido e o resultado líquido recorrente do Grupo REN de 2023 a 2025?' from d
  union all select 'financas/resultados', 2, 'resultado-ponte', 'O que explica a subida do resultado líquido do Grupo REN de 2024 para 2025?' from d
  union all select 'financas/base-ativos', 1, 'rab-negocios', 'Qual foi o RAB médio de cada negócio da REN de janeiro a setembro de 2026, face ao mesmo período de 2025?' from d
  union all select 'financas/base-ativos', 2, 'retorno-rab', 'Qual foi o retorno base do RAB de cada negócio de janeiro a setembro de 2026, e o rendimento das obrigações do Tesouro a 10 anos?' from d
  union all select 'financas/divida', 1, 'divida-ponte', 'O que fez descer a dívida líquida da REN de dezembro de 2025 a setembro de 2026?' from d
  union all select 'financas/divida', 2, 'divida-vencimentos', 'Quando vence a dívida bruta da REN e que liquidez tem disponível?' from d
  union all select 'internacional/transemel', 1, 'aquisicoes-chile', 'Que aquisições fez a REN no Chile e por quanto?' from d
  union all select 'internacional/transemel', 2, 'ebitda-internacional', 'Como evoluiu o EBITDA dos negócios internacionais da REN em 2025 e de janeiro a setembro de 2026?' from d
  union all select 'internacional/electrogas', 1, 'electrogas-acionistas', 'Quem são os acionistas da Electrogas e qual é a participação da REN?' from d
  union all select 'internacional/electrogas', 2, 'electrogas-participacao', 'Quanto rendeu à REN a participação na Electrogas em 2024 e em 2025?' from d
  union all select 'internacional/cahora-bassa', 1, 'hcb-producao', 'Quanto produziu a Hidroeléctrica de Cahora Bassa em 2025, face a 2024, e porquê?' from d
  union all select 'internacional/cahora-bassa', 2, 'hcb-participacao', 'Como evoluíram o justo valor e os dividendos da participação da REN na HCB de 2023 a 2025?' from d
  union all select 'sustentabilidade/emissoes', 1, 'emissoes-ambitos', 'Como evoluíram as emissões de âmbito 1, 2 e 3 do Grupo REN de 2023 a 2025?' from d
  union all select 'sustentabilidade/emissoes', 2, 'emissoes-metas', 'Como estão as emissões da REN em 2025 face às metas de 2030 para os âmbitos 1 e 2 e para o âmbito 3?' from d
  union all select 'sustentabilidade/metano', 1, 'metano-empresas', 'Como evoluíram as emissões de metano da REN de 2023 a 2025, e que empresa do Grupo emite mais?' from d
  union all select 'sustentabilidade/metano', 2, 'sf6-emissoes', 'Como evoluíram as emissões de SF6 da REN e a taxa de fuga de 2023 a 2025, face à meta de 2030?' from d
  union all select 'sustentabilidade/energia-agua', 1, 'energia-consumo', 'Como evoluiu o consumo de energia da REN sem as perdas na rede elétrica de 2021 a 2025, face ao compromisso de 2030?' from d
  union all select 'sustentabilidade/energia-agua', 2, 'agua-consumo', 'Quanta água consumiu a REN em 2025, face a 2022 e à meta de 2030?' from d
  union all select 'sustentabilidade/indicadores', 1, 'esg-notacoes', 'Que notações ESG teve a REN em 2025?' from d
  union all select 'sustentabilidade/indicadores', 2, 'taxonomia', 'Que parte do volume de negócios, do CAPEX e do OPEX da REN estava alinhada com a Taxonomia europeia em 2025 e de janeiro a setembro de 2026?' from d
  union all select 'pessoas/colaboradores', 1, 'colaboradores-anos', 'Quantos colaboradores tinha o Grupo REN no fim de 2023, de 2024 e de 2025, e em setembro de 2026?' from d
  union all select 'pessoas/colaboradores', 2, 'rotatividade', 'Como evoluíram a taxa de rotatividade, as saídas voluntárias e as novas contratações da REN de 2023 a 2025?' from d
  union all select 'pessoas/formacao', 1, 'formacao-horas', 'Quantas horas de formação deu a REN em 2025, face a 2024 e a 2023, e qual foi a média por colaborador?' from d
  union all select 'pessoas/formacao', 2, 'formacao-areas', 'Como se repartiram as horas de formação da REN por área em 2025?' from d
  union all select 'pessoas/seguranca', 1, 'seguranca-indices', 'Como evoluíram os índices de frequência e de gravidade dos acidentes de trabalho na REN de 2023 a 2025?' from d
  union all select 'pessoas/seguranca', 2, 'seguranca-acidentes', 'Quantos acidentes de trabalho e dias perdidos houve em 2025 entre os colaboradores da REN e os prestadores de serviços?' from d

  union all select 'telecom/rede', 1, 'telecom-receitas', 'Como se repartiram as receitas da REN Telecom por mercado em 2025?' from d
  union all select 'telecom/rede', 2, 'telecom-servicos', 'Como variaram em 2025, face a 2024, o volume de negócios da REN Telecom e as receitas de cada serviço?' from d
  union all select 'compras/despesa', 1, 'compras-volume', 'Como evoluiu o volume de compras do Grupo REN e da sua Direção de Compras de 2023 a 2025?' from d
  union all select 'compras/despesa', 2, 'compras-processos', 'Quantos processos de compra adjudicaram o Grupo REN e a Direção de Compras de 2023 a 2025?' from d
  union all select 'compras/fornecedores', 1, 'fornecedores-niveis', 'Como se repartem por nível os fornecedores qualificados da REN, segundo o Relatório Integrado 2025?' from d
  union all select 'compras/fornecedores', 2, 'fornecedores-anos', 'Quantos fornecedores qualificados e quantas qualificações teve a REN de 2023 a 2025?' from d
  union all select 'compras/contratos', 1, 'contratos-empresas', 'Quanto valem os contratos que as empresas do Grupo REN publicaram no portal BASE, por empresa, desde 2024?' from d
  union all select 'compras/contratos', 2, 'contratos-procedimentos', 'Que procedimentos de contratação usaram as empresas do Grupo REN nos contratos publicados no portal BASE desde 2024?' from d
  union all select 'regulacao/proveitos', 1, 'proveitos-eletricidade', 'Que proveitos permitidos fixou a ERSE para as atividades da REN na eletricidade em 2026, face a 2025?' from d
  union all select 'regulacao/proveitos', 2, 'proveitos-gas', 'Que proveitos permitidos fixou a ERSE para as atividades de gás do Grupo REN no ano gás 2025-2026, face a 2024-2025?' from d
  union all select 'regulacao/tarifas', 1, 'tarifas-gas', 'Como variaram as tarifas das infraestruturas de gás da REN no ano gás 2025-2026?' from d
  union all select 'regulacao/tarifas', 2, 'tarifas-acesso', 'Como variaram as tarifas de acesso às redes de eletricidade em 2026, por nível de tensão?' from d
  union all select 'regulacao/reporte', 1, 'reporte-meses', 'Quando têm as empresas do Grupo REN de enviar à ERSE as contas reguladas, os relatórios da qualidade de serviço e as propostas dos planos de rede?' from d
  union all select 'regulacao/reporte', 2, 'reporte-empresas', 'Que obrigações de informação à ERSE têm as empresas do Grupo REN, e de quais há entrega pública conhecida?' from d
  union all select 'garantias-origem/emissao', 1, 'go-tecnologias', 'Quantas garantias de origem foram emitidas em Portugal por tecnologia em ' || (g.ANO - 2) || ', em ' || (g.ANO - 1) || ' e ' || g.ATUAL || '?' from d, g
  union all select 'garantias-origem/emissao', 2, 'go-emissao-producao', 'Quantas garantias de origem foram emitidas em ' || (g.ANO - 2) || ' e em ' || (g.ANO - 1) || ', pela data da emissão e pelo mês de produção?' from d, g
  union all select 'garantias-origem/transferencias', 1, 'go-trocas', 'Quantas garantias de origem Portugal importou e exportou em ' || (g.ANO - 2) || ', em ' || (g.ANO - 1) || ' e ' || g.ATUAL || '?' from d, g
  union all select 'garantias-origem/transferencias', 2, 'go-transferencias', 'Quantas garantias de origem foram transferidas para a DGEG, para o CUR e entre outras contas em ' || (g.ANO - 2) || ', em ' || (g.ANO - 1) || ' e ' || g.ATUAL || '?' from d, g
  union all select 'garantias-origem/cancelamentos', 1, 'go-cancelamentos', 'Quantas garantias de origem foram canceladas pelo CUR e por outros titulares em ' || (g.ANO - 2) || ', em ' || (g.ANO - 1) || ' e ' || g.ATUAL || '?' from d, g
  union all select 'garantias-origem/cancelamentos', 2, 'go-expiradas', 'Quantas garantias de origem expiraram em ' || (g.ANO - 2) || ', em ' || (g.ANO - 1) || ' e ' || g.ATUAL || '?' from d, g
);

-- DATA_AGENT_RUN takes constant arguments, so each question runs as its own statement.
create table if not exists REN_AGENT_QA (ROUTE string, ORD int, CHART string, QUESTION string, RESPONSE string, STARTED_AT timestamp_ltz, ANSWERED_AT timestamp_ltz);

create or replace procedure REN_ANSWER_BANK()
returns string
language sql
as
$$
declare
  c cursor for select ROUTE, ORD, CHART, QUESTION from REN_AGENT_QUESTIONS order by ROUTE, ORD;
  r string; o int; ch string; q string; body string; t0 timestamp_ltz; n int default 0;
begin
  truncate table REN_AGENT_QA;
  for x in c do
    r := x.ROUTE; o := x.ORD; ch := x.CHART; q := x.QUESTION;
    body := to_varchar(object_construct('messages', array_construct(object_construct('role', 'user', 'content', array_construct(object_construct('type', 'text', 'text', :q)))), 'stream', false));
    t0 := current_timestamp();
    execute immediate 'insert into REN_AGENT_QA select ?, ?, ?, ?, SNOWFLAKE.CORTEX.DATA_AGENT_RUN(''REN_INSIGHTS.AI.REN_INSIGHTS_AGENT'', ?), ?, current_timestamp()'
      using (r, o, ch, q, body, t0);
    n := n + 1;
  end for;
  return n || ' questions answered';
end;
$$;

call REN_ANSWER_BANK();

select ROUTE, ORD, try_parse_json(RESPONSE):status::string STATUS, datediff(second, STARTED_AT, ANSWERED_AT) SECS, left(QUESTION, 80) Q
from REN_AGENT_QA order by ROUTE, ORD;
