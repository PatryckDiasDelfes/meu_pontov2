# Android release and signing

## Application identity

The Android application ID and namespace are `com.patryckdias.meuponto`. This identifier is part of the app's published identity. The previous project identifier was `com.example.meu_ponto`. Therefore, this package change installs as a separate app instead of updating the previous installation. Before installing this build over your test workflow, export a JSON backup from the old app, install the new app, restore the backup, and verify the records before uninstalling the old app. Changing the identifier after distribution also creates a separate Android application; do not change it casually.

## Generate the upload keystore

Run this once on a trusted machine with JDK 17 or newer:

```sh
keytool -genkeypair -v \
  -keystore meu-ponto-upload.jks \
  -keyalg RSA -keysize 4096 -validity 10000 \
  -alias meu-ponto-upload
```

Keep the keystore and passwords in a password manager and in at least one secure offline backup. Never commit the keystore or passwords to Git.

## Local release signing

Copy `android/key.properties.example` to `android/key.properties`, then replace the placeholders. The `storeFile` path is relative to the `android/` directory; for a keystore stored at `android/app/meu-ponto-upload.jks`, use `app/meu-ponto-upload.jks`.

```properties
storeFile=app/meu-ponto-upload.jks
storePassword=YOUR_STORE_PASSWORD
keyAlias=meu-ponto-upload
keyPassword=YOUR_KEY_PASSWORD
```

Build:

```sh
flutter build appbundle --release
flutter build apk --release
```

## GitHub Actions secrets

Add these repository Actions secrets before creating a production tag:

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64 encoding of the JKS file |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Alias used when generating the key |
| `ANDROID_KEY_PASSWORD` | Private-key password |

PowerShell encoding:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes(".\\meu-ponto-upload.jks"))
```

Linux/macOS encoding:

```sh
base64 -w 0 meu-ponto-upload.jks
```

The encoded output is sensitive. Paste it directly into the GitHub secret editor; do not place it in a commit, issue, chat, workflow output, or shell history.

## Publish

1. Confirm Flutter CI and Android QA APK are green on the exact commit.
2. Confirm all four Actions secrets exist.
3. Update `version:` in `pubspec.yaml` using a new semantic version and a strictly increasing build number.
4. Commit the version change and wait for CI.
5. Create and push a matching tag, for example `v1.0.2`.
6. The **Android Release** workflow builds a signed APK and AAB, verifies the APK signature, and attaches both files to the GitHub Release.

A manually dispatched run builds and stores artifacts but does not publish a GitHub Release unless it is running from a `v*` tag.

## QA versus production

The **Android QA APK** workflow intentionally uses the debug signing key if no production key is configured. Its artifact is for installation and testing only. Never distribute a QA artifact as the public production release.

The production workflow fails closed when any signing secret is missing. It does not silently fall back to debug signing.
