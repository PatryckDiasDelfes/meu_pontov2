# Firebase Auth + sincronização offline-first

## Estado desta branch

Esta branch inicia a migração da autenticação local para Firebase Authentication (e-mail/senha) e define as regras de isolamento no Firestore. A configuração do projeto Firebase ainda precisa ser vinculada ao aplicativo; não existe API key, project ID ou arquivo FlutterFire válido no repositório e nenhum valor será inventado.

## Arquitetura-alvo

- Firebase Authentication é a identidade única por usuário e mantém a sessão entre instalações.
- Firestore é o espelho remoto por UID: `profiles/{uid}` e `profiles/{uid}/...`.
- O armazenamento local atual continua sendo a fonte de escrita imediata para uso offline.
- Toda mutação local recebe ID estável e timestamp de atualização; uma fila persistente de outbox envia operações pendentes quando a rede voltar.
- Na inicialização e ao recuperar conectividade, baixar alterações remotas e mesclar por ID estável e `updatedAt`, sem apagar registros locais que ainda não foram enviados.
- Exclusões devem usar tombstones versionados; não apagar diretamente durante sincronização para evitar ressuscitar dados.
- Sincronização deve ser por usuário autenticado. Antes de trocar de conta, concluir ou preservar a outbox da conta anterior; nunca enviar dados locais de uma conta para outra.
- PIN/biometria permanecem como bloqueio local opcional, separados da autenticação da conta.

## Cadastro e aprovação

1. Cadastro cria usuário no Firebase Auth.
2. Cria `profiles/{uid}` com papel `member` e status `pending`; o próprio usuário não pode escolher papel ou ativar a própria conta.
3. Um administrador ativo aprova/bloqueia pelo Firestore, protegido por regras.
4. A primeira conta administradora deve ser promovida por operação administrativa confiável no Firebase Console ou Admin SDK, nunca pelo cliente.
5. O cliente bloqueia recursos de conta pendente/bloqueada após consultar o perfil e mantém acesso apenas ao modo local explicitamente escolhido.

## Configuração necessária antes de executar

1. Criar/selecionar um projeto Firebase.
2. Ativar Authentication > Sign-in method > Email/Password.
3. Criar o Firestore em modo produção.
4. Executar `dart pub global activate flutterfire_cli` e `flutterfire configure` para Android (e outras plataformas suportadas).
5. Confirmar o applicationId Android `com.patryckdias.meuponto`.
6. Aplicar `firestore.rules` e promover a primeira conta administradora com Admin SDK/Console.
7. Não commitar chaves de service account, tokens, senhas ou arquivos privados.

## Widget Android — requisito de implementação

O widget precisa executar o registro sem abrir uma Activity. O clique deve chamar um componente Android nativo que:
- valide a fase esperada e a data/escala contra a mesma regra de domínio;
- grave a batida local de forma transacional e idempotente;
- atualize imediatamente RemoteViews;
- publique o evento na outbox de sincronização;
- rejeite duplicidade/conflito e mostre o resultado no próprio widget.

O código atual guarda somente rótulo/última batida em SharedPreferences e o clique abre `MainActivity`. Portanto, não é seguro simplesmente adicionar botões ao layout: primeiro é necessário estabelecer uma persistência compartilhada entre Flutter e Android (ou um executor Dart headless com registro idempotente). Até essa camada existir, o widget não deve anunciar sucesso nem registrar dados em um armazenamento paralelo.

## Critérios de aceite

- Login/cadastro/recuperação de senha com Firebase Auth real.
- Sessão restaurada após encerrar/reabrir e em outro aparelho.
- Perfil pending/active/blocked aplicado também por regras remotas.
- Usuário A não consegue ler/escrever dados do usuário B (testes de regras).
- Modo avião permite consultar e registrar localmente.
- Reconexão sincroniza sem duplicar, perder ou misturar registros.
- Troca de conta não transfere dados entre UIDs.
- Widget registra entrada, intervalo, retorno e saída sem iniciar o app, com validação de duplicidade e atualização refletida no app.
