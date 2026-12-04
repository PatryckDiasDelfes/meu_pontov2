# Meu Ponto V2

Aplicativo Flutter para registro de jornada, acompanhamento de horas e programação de escalas.

## Objetivo desta versão

Reconstruir e estabilizar o Meu Ponto a partir da implementação publicada no repositório anterior, corrigindo especialmente:

- autenticação e persistência de sessão;
- experiência de configuração e visualização da jornada semanal;
- consistência entre programação, batidas, histórico e cálculo do saldo;
- compilação e validação automatizada.

## Princípios de migração

1. O repositório anterior será usado como referência; não será alterado por esta migração.
2. Funcionalidades e regras já implementadas serão preservadas quando estiverem corretas e cobertas por testes.
3. Dados locais, backups e compatibilidade de serialização não poderão ser descartados sem uma estratégia de migração validada.
4. Nenhuma integração de autenticação ou nuvem será considerada funcional sem SDK, configuração, regras de segurança e testes reais.
5. Mudanças serão feitas em etapas pequenas, com commits e validação por GitHub Actions.

## Estado inicial

Este repositório começa com documentação. A migração do código Flutter ocorrerá após a auditoria da branch de referência feature/flexible-schedule-engine do repositório PatryckDiasDelfes/meu_ponto.

## Referência

- Repositório anterior: https://github.com/PatryckDiasDelfes/meu_ponto
- Branch de referência: feature/flexible-schedule-engine
