# Regras trabalhistas brasileiras — especificação do motor de regras

**Status:** proposta técnica com decisões aprovadas  
**Data de referência da pesquisa:** 03/12/2026  
**Branch:** `feature/flexible-schedule-engine`

## Objetivo

Criar um motor separado do cálculo de ponto para identificar eventos trabalhistas e estimar consequências de jornada, descanso e remuneração. O motor deve ser configurável por vínculo, categoria profissional, atividade econômica, localidade, contrato e instrumento coletivo aplicável.

O aplicativo não deve declarar conformidade jurídica definitiva quando faltar informação sobre atividade, autorização para funcionamento, acordo individual, convenção coletiva, acordo coletivo ou regra municipal.

## Decisões aprovadas — experiência básica e recursos trabalhistas

O Meu Ponto deve atender dois níveis de uso sem obrigar todos os usuários a preencherem um cadastro jurídico complexo:

1. **Uso básico — registro e controle de ponto:** a pessoa pode configurar sua jornada/escala e registrar entradas, saídas e intervalos, consultar horas trabalhadas e usar os recursos básicos sem informar sindicato, convenção coletiva ou todos os dados jurídicos do vínculo.
2. **Perfil trabalhista — análise contextual de regras:** quem desejar análises de horas extras, domingos, feriados, descansos e possíveis direitos poderá complementar o perfil com atividade econômica, categoria profissional, local de trabalho, regime contratual e demais informações pertinentes.

A identificação da **atividade econômica do empregador** e da **categoria profissional** é necessária para uma avaliação trabalhista contextualizada, mas não deve bloquear o uso básico do aplicativo. O app deve explicar por que esses dados são solicitados e permitir preenchimento posterior.

### Convenção e acordo coletivo — opcionais

O usuário poderá, se quiser, informar sindicato/categoria, vigência e anexar ou cadastrar a convenção/acordo coletivo. O documento poderá ser analisado para extrair cláusulas relevantes, mas nenhuma cláusula extraída será aplicada automaticamente sem validação e confirmação do usuário.

A ausência de convenção ou acordo coletivo não impede o registro de ponto nem o uso básico. Ela poderá limitar a precisão de algumas avaliações trabalhistas; nesses casos, o app deverá explicar a limitação e apresentar apenas conclusões sustentadas pelas informações disponíveis.

O cadastro deverá permitir atualização quando houver mudança de empregador, função, local de trabalho, enquadramento ou instrumento coletivo.

## Princípios obrigatórios

1. Separar registro de ponto, jornada prevista, saldo de banco de horas e cálculo monetário.
2. Não assumir que todo domingo é feriado ou que todo domingo trabalhado gera automaticamente pagamento em dobro.
3. Não assumir que toda hora excedente será paga em dinheiro: pode existir regime válido de compensação/banco de horas.
4. Não aplicar um percentual ou divisor sem identificar a fonte contratual/normativa.
5. Versionar regras com fonte, vigência inicial/final, abrangência e data da última revisão.
6. Exibir a regra aplicada e a razão do cálculo; sinalizar quando houver dados insuficientes ou conflito normativo.
7. Manter parâmetros por usuário e permitir regras mais favoráveis decorrentes de acordo ou convenção coletiva.
8. Atualizar a base legal sem reprocessar silenciosamente períodos já fechados.
9. Nunca bloquear o registro de ponto ou as funções essenciais por falta de dados opcionais do perfil trabalhista.

## Regras gerais a modelar

### Jornada e horas extras
- Regra geral constitucional/CLT: jornada normal até 8 horas diárias e 44 semanais, salvo regime ou limite específico aplicável.
- Adicional de hora extra: mínimo geral de 50%, podendo existir percentual superior em norma coletiva ou condição contratual.
- Banco de horas: conforme CLT art. 59, pode haver compensação em até 1 ano por acordo/convenção coletiva, até 6 meses por acordo individual escrito, ou no mesmo mês por acordo individual tácito ou escrito, observadas as condições legais.
- Registrar limites, período de apuração, forma de pactuação e prazo de compensação.
- Em rescisão com saldo não compensado, tratar pagamento conforme CLT e regras aplicáveis.

### Descanso entre jornadas e descanso semanal
- Intervalo mínimo geral entre jornadas: 11 horas consecutivas (CLT art. 66).
- Descanso semanal remunerado: 24 horas consecutivas, preferencialmente aos domingos (CLT art. 67 e Lei 605/1949).
- Regras de domingo dependem da atividade e normas específicas. Para comércio em geral, Lei 10.101/2000, art. 6º, prevê repouso coincidente com domingo pelo menos uma vez no período máximo de três semanas, respeitadas normas de proteção e negociação coletiva.
- O motor deve verificar sequências de dias trabalhados e janelas de descanso, mas não deve presumir autorização empresarial ou setorial para trabalho dominical.

### Domingos e feriados
- Trabalho em domingo ou feriado sem compensação aplicável pode gerar pagamento em dobro, conforme Lei 605/1949, art. 9º, e Súmula 146 do TST.
- A concessão de folga compensatória pode afastar a dobra nas hipóteses previstas. O motor precisa saber se a folga foi efetivamente concedida, em qual período, e se a regra específica permite a compensação.
- Para comércio em geral, o trabalho em feriados exige atenção à Lei 10.101/2000, art. 6º-A, à convenção coletiva e à legislação municipal.
- Distinguir feriado nacional, estadual, municipal e ponto facultativo. Ponto facultativo não deve ser tratado automaticamente como feriado para trabalhador do setor privado.
- Distinguir feriado que coincide com a folga semanal, evitando duplicar direitos sem base normativa.
- Regimes especiais, como 12x36, têm tratamento próprio na CLT art. 59-A, inclusive quanto a descanso semanal e feriados na remuneração mensal pactuada; não aplicar regra geral sem verificar o regime.

### Intervalo intrajornada
- CLT art. 71: em trabalho contínuo superior a 6 horas, regra geral de intervalo mínimo de 1 hora; entre 4 e 6 horas, 15 minutos.
- Existem hipóteses legais e negociais de redução/ajuste. O motor deve coletar o instrumento aplicável e não inferir automaticamente que um intervalo reduzido é regular.
- Intervalo não integra a duração do trabalho, como regra.
- A não concessão ou concessão parcial pode gerar consequência indenizatória pelo período suprimido, com adicional legal, observada a legislação aplicável ao período.

### Trabalho noturno
- Implementar regras de período noturno, adicional e hora noturna reduzida de acordo com categoria e regime aplicáveis.
- Não usar uma única regra para todas as categorias; trabalho urbano, rural e regimes especiais podem ter parâmetros distintos.

## Dados do perfil trabalhista

O cadastro deve ser progressivo e opcional para o uso básico. Para avaliações específicas, coletar apenas os dados necessários, indicando o motivo:

- País, estado e município do local de trabalho.
- Setor/atividade econômica do empregador e categoria profissional.
- Regime contratual e tipo de vínculo.
- Regime de jornada: comum, parcial, 12x36 ou outro especial.
- Jornada/limites contratados (diário, semanal, mensal ou ciclo).
- Existência de acordo individual de compensação ou banco de horas, modalidade e data de vigência.
- Existência de convenção/acordo coletivo, sindicato/categoria, vigência e arquivo/referência do instrumento (opcional).
- Percentuais de adicionais, divisor de salário-hora e regras específicas quando conhecidos.
- Regras locais de funcionamento em domingos e feriados, quando relevantes.

Se o usuário não preencher os dados, o sistema deve manter o registro de ponto funcional e classificar a avaliação trabalhista como limitada ou indisponível para as questões que dependam dessas informações.

## Modelo de dados conceitual

### LaborRule
- id, code, title, description;
- sourceType (law, decree, collective_agreement, individual_agreement, court_precedent, company_policy);
- sourceReference, articleOrClause, officialUrl;
- jurisdiction (federal, state, municipality);
- sector/category scope;
- validFrom, validUntil, reviewedAt;
- priority/precedence and applicability conditions;
- parameters (percentages, thresholds, deadlines, rest windows);
- status (draft, active, superseded, needs_review).

### WorkerLegalProfile
- workLocation;
- sector/category;
- employmentRegime;
- applicableAgreements;
- compensationAgreement;
- workingTimeLimits;
- wageCalculationParameters;
- profileValidityPeriod;
- completionLevel / missingInformation.

### LaborEvent / RuleEvaluation
- event type (Sunday work, public holiday work, overtime, missed break, insufficient intershift rest, weekly rest issue);
- source work-day and punch references;
- applicable rule IDs and versions;
- detected facts;
- outcome (compensatory rest due, double pay candidate, overtime premium candidate, warning, insufficient data);
- confidence/status and explanation;
- user confirmation/audit history.

## Resultado esperado na interface

Exemplos de mensagens:
- "Você trabalhou em um feriado. Não encontramos uma folga compensatória vinculada. Verifique se há pagamento em dobro previsto para seu caso."
- "Foi registrada uma folga compensatória em 09/12. A regra aplicada foi X, válida para o período Y."
- "Sua jornada terminou às 22:30 e a próxima começou às 08:00: intervalo entre jornadas inferior a 11 horas. Verifique a ocorrência."
- "Não é possível avaliar a compensação: falta cadastrar o acordo ou convenção coletiva aplicável."

A interface deve dizer "possível direito/ocorrência a conferir" quando a conclusão depender de documento ou contexto não fornecido. Deve também oferecer uma explicação clara sobre quais dados faltam e quais recursos continuam disponíveis sem eles.

## Fontes oficiais iniciais

- CLT, Decreto-Lei 5.452/1943, texto compilado: https://www.planalto.gov.br/ccivil_03/decreto-lei/del5452compilado.htm
- Lei 605/1949, repouso semanal remunerado e feriados: https://www.planalto.gov.br/ccivil_03/leis/l0605.htm
- Lei 10.101/2000, especialmente arts. 6º e 6º-A: https://www.planalto.gov.br/ccivil_03/leis/l10101compilado.htm
- Lei 11.603/2007, alteração das regras de domingos e feriados no comércio: https://www.planalto.gov.br/ccivil_03/_ato2007-2010/2007/lei/l11603.htm
- Súmula 146 do TST e jurisprudência correlata: https://jurisprudencia-backend.tst.jus.br/rest/documentos/2a0ffada7169fa9315a3f66de233f7d7

## Limitações e validação

Este documento é uma especificação de produto/engenharia, não um parecer jurídico. Antes de publicar cálculos como direitos definitivamente devidos, as regras devem ser revisadas por profissional de Direito do Trabalho e confrontadas com instrumentos coletivos vigentes e legislação local.

A base deve ter processo periódico de revisão, testes com casos de referência e trilha de auditoria para toda avaliação.
