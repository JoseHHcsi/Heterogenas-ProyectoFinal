# Trivia Party

Trivia en vivo para fiestas. Un anfitrión proyecta la partida desde **Windows** o la **Web** y
los jugadores responden desde su **Android** (o desde el navegador) en tiempo real. Proyecto
final de Computación Heterogénea.

## Plataformas y entregables

| Plataforma | Entregable | Funciones propias de la plataforma |
|---|---|---|
| Android | `.apk` de release | Vibración al responder y al revelar si acertaste |
| Windows | Instalador `.exe` (Inno Setup) | Importar packs de preguntas desde un archivo CSV del disco |
| Web | URL pública HTTPS (GitHub Pages) | Enlace de invitación `?code=XXXXX` que rellena el código de sala |

## Stack y justificación

- **Flutter (un solo código)** para Android, Windows y Web: la misma UI y lógica en las tres
  plataformas, con ajustes por plataforma en `lib/platform/platform_features.dart`.
- **Supabase** como servicio externo:
  - **Auth**: cuentas con correo y contraseña, la misma cuenta sirve en las tres plataformas.
  - **Postgres + RLS**: salas, jugadores, preguntas y respuestas. Los jugadores nunca pueden
    leer la respuesta correcta; el puntaje se calcula en el servidor (`submit_answer`).
  - **Realtime**: la sala y el marcador se actualizan al instante en todos los dispositivos.

## Pantallas

1. **Login / registro** (`login_screen.dart`)
2. **Inicio**: unirse con código o crear sala eligiendo un pack (`home_screen.dart`)
3. **Sala de espera** con jugadores en vivo (`lobby_screen.dart`)
4. **Partida**: pregunta, cuenta regresiva y 4 opciones (`game_screen.dart`)
5. **Resultados**: podio y ranking (`results_screen.dart`)
6. **Importar CSV** (solo Windows, `import_pack_screen.dart`)

## Configurar Supabase

1. Crea un proyecto en [supabase.com](https://supabase.com).
2. En **SQL Editor** ejecuta `supabase/migrations/0001_trivia_schema.sql` y luego `supabase/seed.sql`
   (crea un pack de ejemplo con 5 preguntas).
3. En **Authentication → Providers → Email** puedes desactivar *Confirm email* para la demo.
4. Copia la **Project URL** y la **publishable key** desde **Project Settings → API Keys**.

## Correr en desarrollo

```bash
flutter pub get
flutter run -d chrome \
  --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Usa `-d windows` o un dispositivo Android en lugar de `chrome` para las otras plataformas.

## Builds de release

El workflow `.github/workflows/release.yml` compila todo en GitHub Actions:

- En cada PR: análisis, pruebas y los tres builds.
- En `main`: además publica la web en GitHub Pages.
- Al crear un tag `v1.0.0`: además crea un GitHub Release con el `.apk` y el instalador `.exe`.

Configuración necesaria en el repositorio (**Settings**):

- **Secrets → Actions**: `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY`.
- **Pages → Source**: *GitHub Actions*.
- Opcional, para firmar el APK con tu propia llave: `ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD` y `ANDROID_KEY_ALIAS`. Sin ellos, el APK se firma con la llave de
  debug (se instala igual, pero no sirve para Play Store).

Para compilar localmente:

```bash
flutter build apk --release --dart-define=...      # build/app/outputs/flutter-apk/app-release.apk
flutter build windows --release --dart-define=...  # luego: ISCC.exe windows\installer\trivia_party.iss
flutter build web --release --dart-define=...      # build/web
```

## Formato del CSV de preguntas

```
pregunta,opción A,opción B,opción C,opción D,correcta
¿Cuántos bits tiene un byte?,4,8,16,32,2
```

La última columna es el número de la opción correcta (1 a 4). Se aceptan `,` o `;` como separador.
