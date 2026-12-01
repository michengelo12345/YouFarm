# YouFarm (app Flutter)

Aplicativo de gestão de fazendas: animais, plantio, finanças e perfil.
Conversa com a API `youfarm-api` (arquivo `youfarm-api.zip`, entregue à parte).

## Primeiros passos

```bash
flutter pub get
flutter analyze
```

### 1. Gerar as pastas de plataforma (android/ios)

Este pacote traz só o código Dart, as fontes e o `pubspec.yaml`. As pastas
`android/` e `ios/` são geradas pelo Flutter (rode na raiz do projeto, de
preferência com o projeto num repositório git ou com uma cópia de segurança):

```bash
flutter create --platforms=android,ios --project-name youfarm .
```

O comando só acrescenta o que falta; ele não reescreve `lib/` nem `pubspec.yaml`.
Confira com `git status` se algum arquivo seu foi alterado.

### 2. Ajustes nas plataformas

**Android**
- `android/app/build.gradle(.kts)`: `minSdk` 23 ou superior (exigência do armazenamento seguro).
- `android/app/src/main/AndroidManifest.xml`: permissão
  `<uses-permission android:name="android.permission.INTERNET"/>` e, no `<application>`,
  `android:allowBackup="false"` (evita restaurar tokens criptografados em outro aparelho).
- Para testar com a API local no emulador (`http://10.0.2.2:3000`), habilite
  `android:usesCleartextTraffic="true"` **apenas** em `android/app/src/debug/AndroidManifest.xml`.

**iOS**
- Versão mínima do iOS: 13.0 (`ios/Podfile`: `platform :ios, '13.0'`).
- Para testar com `http://localhost`, adicione uma exceção de App Transport Security só em debug.

### 3. Executar

A URL da API é informada na compilação (nunca fica fixa no código):

```bash
# API local, emulador Android
flutter run --dart-define=API_URL=http://10.0.2.2:3000

# Produção (em release a URL precisa ser https://)
flutter build apk --release --dart-define=API_URL=https://api.seudominio.com
```

Opcional: `--dart-define=APP_VERSION=1.0.0` (versão exibida em Configurações).

## Assets

- `assets/fonts/`: Montserrat (10 arquivos) e a licença `OFL.txt`. **Já estão incluídos e declarados**
  no `pubspec.yaml`; não é preciso baixar nada.
- Não há imagens: a logo é desenhada em código (`lib/widgets/youfarm_logo.dart`).

## Estrutura de `lib/`

`main.dart`, `app.dart` · `core/` (config, network, router, storage, theme, utils) ·
`models/` · `repositories/` · `providers/` · `widgets/` · `screens/`
