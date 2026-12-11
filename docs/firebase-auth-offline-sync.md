# Firebase Auth + sincronização offline-first

## Implementação inicial nesta branch

- Dependências oficiais `firebase_core`, `firebase_auth` e `cloud_firestore`.
- Opções Firebase por `--dart-define`, sem credenciais inventadas ou service-account no cliente.
- Bootstrap assíncrono idempotente.
- Repositório de contas com cadastro e login por e-mail/senha, reset de senha, sessão Firebase e perfis Firestore.
- Regras Firestore com isolamento por UID e proteção de papel/status contra autoelevação.

## Configuração obrigatória do projeto

1. Criar/selecionar um projeto Firebase.
2. Ativar Authentication > Sign-in method > Email/Password.
3. Criar o Firestore em modo produção.
4. Obter os valores públicos do app Android no Firebase Console:
   - `FIREBASE_API_KEY`
   - `FIREBASE_PROJECT_ID`
   - `FIREBASE_MESSAGING_SENDER_ID`
   - `FIREBASE_APP_ID_ANDROID`
5. Aplicar as opções no build com `--dart-define` (não incluir service-account, tokens ou senhas).
6. Aplicar `firestore.rules`.
7. Promover a primeira conta administradora por Firebase Console/Admin SDK, alterando seu perfil para `role=admin` e `status=active`. O app cliente não pode criar administrador.
8. Para Web/iOS, configurar também os respectivos APP_ID e validar cada plataforma.

## Fluxo de conta

- Cadastro cria usuário no Firebase Auth e perfil `profiles/{uid}` como `member/pending`.
- Login autentica no Firebase Auth e carrega o perfil remoto.
- Recuperação usa o e-mail de redefinição do Firebase.
- A aprovação/bloqueio é controlada por perfil Firestore e regras, não por preferência local.
- PIN/biometria continuam sendo bloqueio local opcional e separados da identidade online.

## Offline-first e sincronização (etapa seguinte)

O banco local atual permanece preservado. A sincronização deve ser feita por UID, com outbox persistente, IDs estáveis, timestamps `updatedAt`, tombstones para exclusões e merge determinístico. Não se deve sincronizar dados de um usuário antes de associar os registros locais à conta correta. A troca de conta exige isolamento dos dados locais para impedir vazamento entre UIDs.

## Widget Android (etapa seguinte)

O widget atual abre `MainActivity` e mantém apenas um snapshot visual em SharedPreferences. Não pode ser convertido em registro real adicionando apenas botões: é necessário implementar uma escrita idempotente no mesmo repositório local usado pelo Flutter e atualizar o widget por RemoteViews, sem iniciar Activity. O widget deve publicar o evento na outbox para sincronização posterior. Nenhum sucesso pode ser exibido antes da confirmação da gravação.

## Critérios de aceite

- Login/cadastro/reset com Firebase Auth real.
- Sessão restaurada entre reinicializações e aparelhos.
- Perfil pending/active/blocked aplicado também por regras remotas.
- Testes de regras impedem usuário A de acessar dados de B.
- Modo avião permite consultar e registrar localmente.
- Reconexão sincroniza sem duplicar/perder registros.
- Troca de conta não mistura dados entre UIDs.
- Widget registra as quatro etapas sem abrir o app e reflete a gravação no Flutter.
