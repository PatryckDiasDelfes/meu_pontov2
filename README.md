# Meu Ponto V2

Aplicativo Flutter de controle pessoal de jornada, batidas, escalas e banco de horas. Os registros e as contas locais ficam no aparelho ou no perfil do navegador. A exportação de backup permite transferir os registros entre instalações.

## Desenvolvimento

Use Flutter 3.50.2, a mesma versão do GitHub Actions.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub --no-fatal-infos
flutter test --no-pub
flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run
```

O resultado Web fica em `build/web`. Publique essa pasta com HTTPS. Para trocar de domínio ou de instalação, exporte um backup na versão anterior e importe na nova antes de registrar novas batidas.

No Android, defina o identificador do aplicativo e configure `android/key.properties` com `storeFile`, `storePassword`, `keyAlias` e `keyPassword` para assinar o bundle de produção. No iOS, configure o identificador e a assinatura no Xcode. Os lembretes do dispositivo são agendados para os próximos 14 dias e atualizados ao abrir o app.

## Widget de ponto no Android

Na tela inicial do Android, abra o seletor de widgets e adicione **Meu Ponto**. Toque no widget para abrir a confirmação da próxima batida. Quando o PIN está ativo, o widget mantém um rótulo genérico e o app pede o desbloqueio. A ação exibida é atualizada ao abrir o app e ao mudar a jornada. O Android pode atualizar a tela inicial com atraso, e a confirmação sempre consulta a jornada atual.

## Origem

A base Flutter veio de [meu_ponto, commit 65ece54](https://github.com/PatryckDiasDelfes/meu_ponto/tree/65ece549b0a6a8d36fe3b6e0d2c5622fee2e6107). Os backups JSON e os dados locais dessa base seguem compatíveis. A sincronização entre aparelhos depende de uma integração futura.
