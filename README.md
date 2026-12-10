# Meu Ponto V2

Aplicativo Flutter offline-first para controle pessoal de jornada, batidas, escalas e banco de horas. Os registros permanecem no dispositivo ou no perfil do navegador. A exportação e a restauração de backup JSON permitem transferir os dados entre instalações.

## Requisitos

- Flutter 3.44.0 (canal stable)
- Dart 3.13 ou superior
- Java 17 para builds Android

## Desenvolvimento

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run
flutter build apk --release --no-pub
```

O resultado Web fica em `build/web`. Publique essa pasta com HTTPS. Antes de trocar de domínio, navegador ou instalação, exporte um backup na versão anterior e importe-o na nova antes de registrar novas batidas.

## Android

O identificador Android adotado nesta versão é `com.patryckdias.meuponto`. A base anterior usava `com.example.meu_ponto`; por isso, esta versão será instalada como um aplicativo separado, não como atualização direta. Antes de instalar, abra a versão antiga, exporte um backup JSON e mantenha-a instalada até confirmar que o backup foi importado corretamente na nova versão. Alterar o identificador depois da publicação também será tratado como um novo aplicativo pelo Android e pelas lojas.

O workflow **Android QA APK** gera um APK de validação assinado com a chave de debug quando a keystore de produção não está presente. Esse artefato serve para testes e não deve ser distribuído como release público.

Para publicar uma versão assinada, configure a keystore e os secrets descritos em [docs/RELEASE.md](docs/RELEASE.md). O workflow **Android Release** é acionado por uma tag `v*` ou manualmente. Nunca versione arquivos `.jks`, `.keystore`, `key.properties` ou senhas.

## Persistência e backups

A aplicação continua offline-first. A camada local atual mantém um snapshot JSON versionado no armazenamento local, com leitura compatível com as chaves legadas. O formato de backup exportado é independente do mecanismo interno de persistência.

A migração para SQLite/Drift exige teste de migração real a partir de instalações existentes e validação de restauração antes de remover o armazenamento legado. Não faça limpeza manual dos dados do aplicativo durante essa migração.

## Widget de ponto no Android

Na tela inicial do Android, abra o seletor de widgets e adicione **Meu Ponto**. Toque no widget para abrir a confirmação da próxima batida. Quando o PIN está ativo, o widget mantém um rótulo genérico e o app pede o desbloqueio. A ação exibida é atualizada ao abrir o app e ao mudar a jornada. O Android pode atualizar a tela inicial com atraso, e a confirmação sempre consulta a jornada atual.

## Sincronização

A sincronização remota permanece desativada neste escopo. O aplicativo funciona localmente e os dados podem ser transferidos por backup. Nenhuma configuração Firebase foi alterada.

## Origem

A base Flutter veio de [meu_ponto, commit 65ece54](https://github.com/PatryckDiasDelfes/meu_ponto/tree/65ece549b0a6a8d36fe3b6e0d2c5622fee2e6107). Os backups JSON e os dados locais dessa base seguem compatíveis.
