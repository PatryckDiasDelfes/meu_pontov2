# Especificação técnica — Motor de jornadas e escalas flexíveis

**Status:** especificação em implementação incremental; núcleo de domínio flexível iniciado  
**Branch:** `feature/flexible-schedule-engine`  
**Base:** `main`  
**Objetivo:** permitir que diferentes trabalhadores configurem jornadas fixas, rotativas, irregulares e variáveis, sem vincular a expectativa de trabalho ao dia da semana.

## 1. Decisões funcionais já confirmadas

1. O aplicativo deve atender terceiros com jornadas e escalas diferentes; os horários do proprietário são apenas um cenário de teste.
2. O usuário poderá trabalhar com:
   - escala planejada antecipadamente no calendário;
   - jornada sob demanda, sem escala previamente cadastrada;
   - modelo híbrido, combinando os dois.
3. O sistema deve permitir escalas 5x2, 6x1, 4x3, 12x36 e personalizadas, sem limitar a lógica a esses modelos.
4. Dias de trabalho e folgas podem variar, inclusive domingos e feriados.
5. Uma alteração em uma data não deve alterar automaticamente outras datas nem apagar o histórico.
6. Jornada prevista, registros efetivos e apuração de saldo são conceitos independentes.
7. O relógio da tela inicial deve exibir HH:mm:ss e continuar atualizando a cada segundo.
8. O usuário deve poder escolher como deseja tratar diferenças entre jornada prevista e realizada: banco de horas, apuração de horas extras para pagamento ou controle informativo sem compensação financeira pelo aplicativo. Essa escolha não determina, por si só, o enquadramento jurídico do vínculo.
9. A carga horária poderá ser definida por jornada/data, por total semanal ou mensal, ou por ciclo. Essas referências podem coexistir com programação individual por data.
10. No modo sob demanda, se não houver expectativa cadastrada para uma data, o app registra o tempo efetivamente trabalhado sem gerar saldo positivo ou negativo. O usuário poderá informar a expectativa posteriormente para calcular a diferença daquela data.
11. Uma jornada poderá conter múltiplos períodos de trabalho, permitindo vários intervalos de durações diferentes. O modelo de períodos deve permitir turnos que atravessem a meia-noite.

## 2. Modalidades de apuração — decisão aprovada

O usuário aprovou três modalidades independentes:

### 2.1 Banco de horas
- Manter saldo acumulado em horas/minutos.
- Configurar saldo inicial e data de início do controle.
- Configurar modalidade e vigência do acordo de compensação, quando houver.
- Controlar prazos e vencimentos de créditos conforme o acordo e a legislação aplicável.
- Separar créditos, débitos, compensações e ajustes manuais, todos auditáveis.
- Não presumir que existe banco de horas válido apenas porque o usuário escolheu essa modalidade no app.

### 2.2 Horas extras para pagamento
- Apurar horas potencialmente excedentes e apresentar demonstrativo monetário quando os parâmetros necessários estiverem configurados.
- Permitir valor-hora direto ou salário-base, divisor e adicionais configuráveis.
- Diferenciar dias úteis, domingos, feriados, faixas horárias e percentuais quando as regras aplicáveis exigirem.
- Não converter automaticamente horas extras em banco de horas.
- Sinalizar valores como estimativas quando faltarem dados contratuais, coletivos ou legais.

### 2.3 Controle informativo de horas (sem compensação financeira pelo app)
- Registrar e exibir horas efetivamente trabalhadas e diferenças em relação à jornada prevista.
- Não acumular essas diferenças em banco de horas e não gerar cálculo de pagamento.
- Não interpretar a opção como renúncia a direitos trabalhistas nem afirmar que a pessoa não tem direito a receber ou compensar horas.
- Permitir exportar relatórios de horas realizadas e previstas.
- Se o usuário mudar de modalidade, preservar o histórico e registrar a data de vigência da alteração; não recalcular períodos fechados silenciosamente.

A modalidade escolhida controla a forma de apresentação e apuração dentro do aplicativo. Não substitui acordo válido, contrato, convenção coletiva ou determinação legal.

## 3. Cenário de referência para testes

Jornada habitual informada:
- Entrada: 08:50
- Saída: 17:10
- Intervalo: 60 minutos
- Trabalho líquido: 7h20

Jornada de domingo informada:
- Entrada: 13:45
- Saída: 20:00
- Intervalo: 15 minutos
- Trabalho líquido: 6h00

Esses horários não devem ser valores padrão globais do aplicativo.

## 4. Diagnóstico do código atual

- `WeekdaySchedule` representa somente um dia da semana, com duração esperada e intervalo; não representa horários previstos nem ciclos variáveis.
- `UserSettings.scheduleFor(date)` seleciona a jornada pelo número do dia da semana.
- `WorkDay.expectedWork` e `expectedBreak` permitem sobrescrever durações, mas não guardam uma programação completa de turnos por data.
- `TimeCalculationService.expectedFor()` usa a jornada semanal como fallback.
- `accumulateBank()` apura dias completos e ausências com base nessa expectativa; portanto, uma expectativa incorreta contamina o saldo.
- O calendário infere folga/trabalho a partir da programação semanal quando não encontra registros.
- O banco local usa SharedPreferences com JSON e `schemaVersion = 1`; a evolução precisa preservar compatibilidade com dados e backups existentes.
- O relógio já atualiza a cada segundo; a extensão `asBrTime` omite os segundos.

## 5. Arquitetura de domínio proposta

### 5.1 Perfil de jornada

Configura regras gerais do trabalhador, sem determinar por si só quais datas serão trabalhadas:
- modalidade de programação: planejada, sob demanda ou híbrida;
- modalidade de apuração: banco de horas, horas extras para pagamento ou controle informativo;
- permissão para jornada noturna;
- regras de carga horária/expectativa que o usuário informar, podendo usar uma ou mais referências:
  - **Por jornada/data:** informar diretamente a duração ou os turnos esperados em cada data.
  - **Por total semanal ou mensal:** informar a carga contratual do período, que deverá ser distribuída conforme a escala/programação aplicável, sem presumir distribuição uniforme quando ela não estiver definida.
  - **Por ciclo:** informar a carga total e a duração do ciclo (por exemplo, 14, 21 ou 28 dias), vinculando a apuração a uma data-âncora.
- a programação/expectativa específica de uma data prevalece para aquela data sobre uma distribuição derivada de carga semanal, mensal ou de ciclo; exceções não devem modificar outras datas nem alterar o total contratual sem ação explícita do usuário.
- o sistema deve impedir dupla contagem entre carga global e jornadas já atribuídas às datas. A regra de distribuição dos totais semanais/mensais e de ciclo ainda deverá ser detalhada antes da implementação;
- parâmetros financeiros quando a modalidade exigir cálculo monetário.

### 5.2 Modelo de turno

Um turno deve representar horários previstos, e não apenas uma duração:
- hora de início;
- hora de fim;
- intervalo previsto (com possibilidade de zero);
- um ou mais períodos de trabalho no mesmo dia, se necessário;
- indicação de término no dia seguinte;
- duração líquida calculada a partir dos períodos e intervalos.

Não assumir que toda jornada tem exatamente um intervalo ou que o intervalo é sempre de uma hora.

### 5.3 Programação por data

Cada data poderá ter um estado explícito:
- trabalho programado, com um ou mais turnos;
- folga programada;
- feriado/afastamento/ausência conforme os status existentes;
- não programada (estado distinto de folga);
- jornada informada sob demanda.

A programação deve ser independente dos registros de ponto. Uma mudança de escala não pode reescrever registros efetivos.

### 5.4 Modelos e recorrências

Modelos 5x2, 6x1, 4x3 e 12x36 devem ser atalhos para gerar programação, não tipos rígidos usados diretamente pelo motor de cálculo.

O motor precisa suportar:
- ciclos com dias de trabalho e descanso;
- data de início/âncora do ciclo;
- turnos diferentes por posição do ciclo;
- exceções por data;
- geração de períodos futuros;
- edição de uma data sem alterar a recorrência original;
- combinação de programação recorrente e alterações manuais.

### 5.5 Apuração

O motor deve calcular separadamente:
1. duração efetivamente trabalhada;
2. duração prevista para aquela data;
3. diferença diária;
4. saldo acumulado de banco, somente na modalidade de banco;
5. horas extras informativas ou remuneráveis, conforme a modalidade e o regime configurados;
6. valor monetário, somente quando a modalidade for pagamento e os parâmetros necessários estiverem definidos.

Uma data não programada não pode ser tratada silenciosamente como folga nem como jornada zero para gerar débito. A interface deve indicar que falta programação ou expectativa de jornada.

No modo sob demanda, quando não existir expectativa para a data, o registro efetivo é preservado e exibido, mas não gera crédito nem débito. O usuário pode cadastrar a expectativa posteriormente; então o motor recalcula a diferença daquela data de forma rastreável, sem alterar os registros de ponto. A inclusão posterior deve respeitar fechamentos mensais e trilha de auditoria.

## 6. Compatibilidade e migração

- Manter leitura de configurações antigas sem exigir que o usuário perca dados.
- Converter os antigos `WeekdaySchedule` em um modelo de compatibilidade ou programação semanal inicial.
- Não gerar retroativamente folgas ou jornadas específicas que nunca foram registradas.
- Preservar `WorkDay`, `TimeEntry`, histórico de edição, fechamento mensal e backups.
- Introduzir versão de schema nova somente com migração testada e reversível por backup.
- Definir precedência explícita entre expectativa antiga gravada em `WorkDay`, programação nova por data e perfil geral.

## 7. Estratégia de testes

Cobrir pelo menos:
- 5x2, 6x1, 4x3 e 12x36;
- ciclo irregular e folgas móveis;
- domingo trabalhado e domingo de folga em semanas diferentes;
- alteração pontual sem alterar recorrência;
- modo planejado, sob demanda e híbrido;
- data não programada;
- turno que atravessa meia-noite;
- turnos com intervalo zero, curto e longo;
- múltiplos intervalos/períodos;
- jornada incompleta e ausência;
- saldo inicial positivo e negativo;
- período anterior à data inicial do banco;
- compatibilidade com configurações e backups da versão anterior;
- cálculo monetário separado do saldo em horas;
- cada uma das três modalidades de apuração;
- troca de modalidade com preservação do histórico e data de vigência.

## 8. Pontos que exigem decisão antes da implementação

1. **Distribuição da carga semanal/mensal e por ciclo:** definir algoritmos e regras de distribuição quando a programação não detalhar a expectativa de cada data, incluindo semanas ou meses que atravessam limites de ciclo.
2. **Intervalos efetivos:** concluir a evolução dos registros de ponto para armazenar múltiplos pares de saída/retorno de intervalo, preservando a leitura dos registros antigos.
3. **Banco de horas:** definir como tratar dias sem registro, faltas, feriados e folgas, além de prazos e expiração de créditos.
4. **Pagamento de extras:** coletar valor-hora direto ou salário-base + divisor + adicional por tipo de dia/faixa; não embutir percentuais legais sem configuração e validação.
5. **Histórico:** alterações de programação ou inclusão retroativa de expectativa após fechamento mensal devem exigir reabertura ou fluxo controlado e registrar auditoria.

## 9. Ordem de implementação proposta

1. Aprovar as regras pendentes e a precedência entre modelos.
2. Criar modelos de domínio e serialização compatível.
3. Criar testes de unidade para o motor de escala e apuração.
4. Migrar o serviço de cálculo para consumir a programação por data.
5. Adaptar calendário, detalhe do dia, configurações e onboarding.
6. Atualizar banco de horas, relatórios, fechamento mensal e notificações.
7. Exibir segundos no relógio.
8. Executar testes, análise estática e revisão do diff antes de abrir PR.

**Importante:** este documento registra decisões e propostas. Ainda não altera o comportamento do aplicativo.


## 10. Implementação incremental — estado do código

Na branch `feature/flexible-schedule-engine`, foi iniciado o núcleo de domínio:

- Criados `flexible_schedule_models.dart` e `flexible_schedule_engine.dart` para modos planejado/sob demanda/híbrido, regras semanais, ciclos com data-âncora, exceções por data, períodos múltiplos e carga contratual por data/semana/mês/ciclo.
- A serialização opcional do perfil flexível foi adicionada a `UserSettings`; configurações antigas continuam podendo ser lidas sem esse campo.
- O serviço de cálculo passou a consultar o perfil flexível quando configurado. Dias sem expectativa são identificados por `DailyBalance.hasExpectation` e não geram crédito/débito no banco.
- Foram adicionados testes de unidade para resolução de escala, precedência de exceção, ciclos, períodos noturnos, serialização e apuração sem expectativa.
- O relógio da tela inicial passou a exibir `HH:mm:ss`; os horários do histórico continuam em `HH:mm`.
- A tela inicial passou a sinalizar explicitamente quando não existe jornada prevista e evita apresentar saldo diário fictício nessa situação.

**Limites desta etapa — não considerar o recurso concluído:**
- A interface ainda não permite configurar e editar a nova programação; a tela semanal antiga permanece.
- O registro efetivo ainda usa os quatro tipos antigos de evento e não suporta múltiplos intervalos reais por dia.
- A carga semanal/mensal/ciclo é armazenada como referência de período, mas ainda não é distribuída automaticamente entre datas. Essa distribuição requer política explícita para não inventar expectativas.
- Os modelos 5x2/6x1/4x3/12x36 ainda não possuem assistente de geração de escala.
- A migração de schema/backup e a integração com calendário, fechamento mensal, relatórios e onboarding ainda não foram concluídas.
- O motor trabalhista brasileiro permanece separado e não foi integrado ao cálculo de horas nesta etapa.
- Os testes foram adicionados ao repositório, mas ainda precisam ser executados em ambiente Flutter/Dart; não há confirmação de execução bem-sucedida nesta alteração.

Esta implementação é uma base técnica incremental e não altera `main`. Não deve ser apresentada como substituta de validação jurídica nem como cálculo definitivo de direitos trabalhistas.


## 11. Continuação da implementação — 03/12/2026

### Entregue nesta etapa

- A tela **Programação de jornada** passou a permitir selecionar escala antecipada, jornada sob demanda ou modo híbrido.
- A tela permite editar regras semanais como trabalho, folga ou não definido, com duração esperada por dia.
- A tela permite cadastrar carga contratual por jornada/data, semana, mês ou ciclo, armazenada no perfil flexível.
- O calendário passou a consultar o perfil flexível para distinguir folgas programadas de datas sem programação.
- No calendário, o usuário pode cadastrar ou alterar a expectativa de uma data específica. A alteração é salva no perfil flexível e auditada; datas em mês fechado exigem reabertura.
- O cálculo de jornada passou a derivar intervalos planejados a partir dos espaços entre períodos de trabalho e a saída prevista pelo fim do último período programado.
- Foram ampliados os testes de serialização de `UserSettings`, compatibilidade com configurações antigas e cálculo de jornadas com vários períodos.
- Foi adicionado workflow de CI para executar `flutter analyze` e `flutter test` em pushes e pull requests.

### Limitações ainda abertas

- A interface de programação semanal ainda edita duração total por dia; não permite montar visualmente os horários de início/fim de cada período.
- A modelagem aceita vários períodos, mas os registros efetivos de ponto ainda suportam apenas um par de início/fim de intervalo. O fluxo de batidas e a linha do tempo precisam ser evoluídos para múltiplos intervalos reais.
- Os ciclos personalizados estão no domínio, mas ainda falta uma interface para configurar data-âncora, padrão e atalhos 5x2, 6x1, 4x3 e 12x36.
- A carga semanal, mensal ou por ciclo é armazenada, mas ainda não é distribuída automaticamente pelas datas. Não gerar saldos com base nesses totais até definir e testar uma política de alocação.
- O perfil trabalhista e o motor de avaliação legal continuam especificados, mas ainda não implementados.
- A migração de schema permanece na versão 1. O novo campo é opcional no JSON de configurações, e foi incluído teste para leitura de configurações antigas; a estratégia de migração formal e validação de backups ainda precisa ser concluída.
- O workflow de CI foi criado, mas não há execução confirmada nesta sessão. Os testes e a análise estática ainda não foram executados localmente porque o ambiente disponível não possui Flutter/Dart.

A branch permanece isolada de `main`. Esta etapa não conclui o motor trabalhista nem autoriza apresentar os resultados como parecer jurídico.


## 12. Validação automatizada e presets — 03/12/2026

### Novas entregas

- Atalhos de ciclo implementados para 5x2, 6x1, 4x3 e 12x36.
- Ciclos usam data-âncora e cálculo por dias de calendário em UTC para evitar deslocamentos por mudanças de horário local.
- A tela de programação permite selecionar esses atalhos, alterar a data-âncora e ajustar a duração padrão dos dias trabalhados.
- O padrão 12x36 é representado por ciclo de dois dias: um dia de trabalho de 12 horas seguido de um dia sem jornada. A recorrência de 48 horas representa 36 horas de descanso entre o fim de um turno de 12 horas e o início do próximo.
- Exceções por data agora prevalecem também sobre expectativas legadas armazenadas diretamente em `WorkDay`, inclusive quando a exceção declara que não há expectativa.
- O calendário permite cadastrar a expectativa posterior de uma data, com registro de auditoria e bloqueio de alteração em mês fechado.
- A validação de registros agora detecta eventos em data posterior à entrada quando a opção de jornada noturna está desativada.
- Diretórios de assets declarados no `pubspec.yaml` foram preservados no Git mesmo quando ainda vazios.

### Validação

O GitHub Actions executou com sucesso no commit `d30e26c77481e3c2acb01b26e78b4fafb43343d3`:
- instalação das dependências;
- `flutter analyze --no-fatal-infos --no-fatal-warnings`;
- `flutter test`.

A análise estática foi concluída com sucesso. O comando não trata avisos e informações preexistentes do repositório como falhas; erros de análise continuam bloqueando a execução.

### Pendências funcionais relevantes

- Múltiplos períodos já existem no modelo de programação, e seus intervalos e saída prevista são calculados. **O registro efetivo ainda não aceita vários pares de saída/retorno de intervalo no mesmo dia.**
- O editor ainda não oferece criação visual de horários de início e fim de cada período, apenas a duração esperada.
- Ciclos personalizados arbitrários podem ser preservados no modelo, mas o editor ainda não oferece um construtor completo para eles.
- Totais semanais, mensais e por ciclo são cadastráveis, mas ainda não são distribuídos automaticamente pelas datas.
- O perfil trabalhista opcional, as modalidades de apuração e o motor de regras legais continuam pendentes de implementação. A especificação trabalhista permanece como base de requisitos; nenhum cálculo jurídico definitivo foi habilitado.
- A validação de backups, integração de relatórios e fechamento/reabertura para mudanças retroativas ainda precisam de testes específicos adicionais.

A implementação segue em `feature/flexible-schedule-engine`. Não houve merge nem alteração de `main`.

### Registros efetivos com múltiplos intervalos

- O histórico de batidas aceita ocorrências repetidas de saída e retorno de intervalo, preservadas como eventos independentes no JSON e nos backups existentes.
- A fase da jornada é derivada da última batida cronológica: entrada permite iniciar intervalo; saída para intervalo exige retorno; retorno permite encerrar a jornada ou iniciar outro intervalo; saída final conclui a jornada.
- O cálculo de tempo trabalhado soma todos os segmentos entre entrada/retorno e saída para intervalo/saída final. O cálculo de intervalo soma todos os pares de saída/retorno, incluindo intervalo ainda aberto.
- A tela inicial apresenta todas as batidas em ordem cronológica e oferece a ação opcional “Registrar outro intervalo” antes da saída final.
- Edição e exclusão por tipo preservam ocorrências repetidas; o desfazer de uma batida remove somente o evento criado, identificado por ID.
- A validação rejeita retorno sem saída, intervalo sobreposto, saída durante intervalo e eventos após a saída final.
