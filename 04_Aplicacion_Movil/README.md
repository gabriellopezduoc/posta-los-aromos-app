# App Flutter — MediApp Los Aromos

Aplicación de pacientes y cuidadores de la Posta Rural Los Aromos. Consume
**solo** la API de `../03_API/`; nunca consulta Supabase directamente.

- Estado y prioridades: [`PLAN.md`](PLAN.md)
- Diseño y decisiones: [`ARQUITECTURA.md`](ARQUITECTURA.md)
- Plan del Sprint 3 y texto exacto del modal: `../03_API/docs/sprint3.md`

## 1. Funcionalidades implementadas

| Funcionalidad | Estado |
|---|---|
| Login por RUT + JWT (`POST /auth/login`, `GET /auth/me`) | Implementado |
| Sesión persistente cifrada (Keychain/Keystore/web) y validación al arrancar | Implementado |
| Agenda de cupos disponibles con profesional y filtros por fecha/especialidad (P2-2) | Implementado |
| Reserva online con `Idempotency-Key` y `client_request_id` | Implementado |
| Modal offline bloqueante (texto exacto CA-04.5 / CA-04B.4) | Implementado |
| Cola FIFO de propuestas cifrada + sincronización al reconectar | Implementado |
| Reintentos con espera creciente y reconciliación | Implementado |
| Aviso «La hora ya fue tomada» con alternativas seleccionables que inician una reserva nueva (P2-1) | Implementado |
| Pantalla OTP: código, vigencia, intentos, reenvío | Implementado |
| «Mis horas» con estados, detalle, cancelar y reprogramar (P2-4) | Implementado |
| Seguimiento clínico: derivaciones (solicitar, ver estado y, como personal, cambiarlo) y controles periódicos (HU-08/HU-09) | Implementado |
| Información pública: ficha de la posta, rondas médicas y contactos de emergencia (HU-11) | Implementado |
| Reportes de asistencia por profesional con rango de fechas, CSV, PDF y comparación vs línea base 33 % (HU-10, solo personal) | Implementado |
| APK Android instalable (`build_apk.ps1`, `dist/`) | Implementado |
| Tema Material 3, español, Edge/Chrome/Android/iOS | Implementado |

Limitaciones conocidas (ver `PLAN.md`): la cola se cifra con
`flutter_secure_storage` (no SQLCipher) para funcionar también en web; el APK usa
firma de depuración y HTTP local. Las alternativas del conflicto ya inician una
reserva directa al tocarlas (P2-1, 13/12/2026).

## 2. Requisitos

- Flutter **3.50.3** estable (Dart 3.14.3) en `C:\Users\gabol\flutter`.
- Python del venv de la API en `../03_API/.venv`.
- Navegador Edge o Chrome para la demo web.
- API accesible en `http://127.0.0.1:8000`.
- Para compilar el APK: JDK 17 en `C:\Users\gabol\Android\jdk17` y Android SDK
  en `C:\Users\gabol\Android\sdk` (ver sección 5).

## 3. Demo en un comando (recomendado)

Desde esta carpeta:

```powershell
.\run_demo.ps1
```

El script:

1. Levanta el gateway OTP local en `127.0.0.1:8090` (simula la pasarela SMS).
2. Levanta la API en `127.0.0.1:8000` con `OTP_CANAL=SMS` y
   `NOTIFICATION_BACKEND=webhook`.
3. Abre la app en Edge (`flutter run -d edge`).
4. Al salir, detiene API y gateway.

No modifica `.env`: las variables se aplican solo a los procesos de la demo.

### Leer el código OTP

El gateway de demo guarda el código en un archivo temporal:

```powershell
Get-Content "$env:TEMP\mediapp_otp_demo.log" -Tail 5
```

Cada línea es un JSON con `canal`, `destinatario`, `hora_id`, `codigo` y la hora
de recepción. En producción ese archivo no existe: el código viaja al proveedor
real de correo/SMS y nunca se escribe en la API ni en la base de datos.

También puedes usar `-NoFlutter` si solo necesitas API + gateway:

```powershell
.\run_demo.ps1 -NoFlutter
```

## 4. Ejecución manual

Terminal 1 — API:

```powershell
cd ..\03_API
Remove-Item Env:DATABASE_URL -ErrorAction SilentlyContinue
$env:OTP_CANAL = "SMS"
$env:NOTIFICATION_BACKEND = "webhook"
$env:NOTIFICATION_WEBHOOK_URL = "http://127.0.0.1:8090/webhook"
& ".venv\Scripts\python.exe" -m uvicorn main:app --reload
```

Terminal 2 — gateway OTP de demo:

```powershell
cd ..\03_API
& ".venv\Scripts\python.exe" tools\otp_gateway_demo.py --port 8090
```

Terminal 3 — app:

```powershell
flutter run -d edge
```

Si falta `flutter` en el PATH:

```powershell
& "C:\Users\gabol\flutter\bin\flutter.bat" run -d edge
```

### Apuntar a otra API

```powershell
flutter run -d edge --dart-define=API_BASE_URL=http://192.168.1.10:8000
```

## 5. APK Android

APK compilado: `dist/MediaApp-0.1.0-release.apk` (49 MB, firmado con la clave
de depuración, `compileSdk 36`, `minSdk 24`). La URL de la API queda compilada
dentro del APK; el que está en `dist/` apunta a `http://192.168.1.16:8000`.

### Instalar en un teléfono

1. Conecta el teléfono por USB con depuración USB activa.
2. Expone la API en la red local (el teléfono debe estar en la misma Wi-Fi):

   ```powershell
   .\run_demo.ps1 -Lan -NoFlutter
   ```

   La salida muestra la IP y la URL que debe usar el APK. Windows puede pedir
   permiso de firewall para `python.exe` la primera vez: hay que permitirlo.

3. Instala:

   ```powershell
   & "C:\Users\gabol\Android\sdk\platform-tools\adb.exe" install -r "dist\MediaApp-0.1.0-release.apk"
   ```

4. Abre **MediApp** e inicia sesión con `11111111-1` / `paciente123`.

El teléfono no puede usar `127.0.0.1`: esa dirección lo apunta a sí mismo. Si la
IP del PC cambia, recompila el APK con la nueva dirección.

### Recompilar

```powershell
.\build_apk.ps1                                   # usa la IP local actual
.\build_apk.ps1 -ApiUrl http://192.168.1.50:8000  # IP fija
.\build_apk.ps1 -Debug                            # APK de depuración
```

El script configura `JAVA_HOME`/`ANDROID_HOME`, compila y copia el resultado a
`dist/MediaApp-<version>-<modo>.apk`.

### Notas técnicas

- `android/app/src/main/AndroidManifest.xml` declara `INTERNET` y
  `usesCleartextTraffic="true"` porque la demo usa HTTP local. En producción se
  debe quitar y servir la API por HTTPS.
- La firma es de depuración: instala y ejecuta, pero Google Play la rechazaría.
- El emulador no es viable en este equipo (`VirtualizationFirmwareEnabled: False`);
  la prueba es en teléfono físico.
- No se pudo verificar el APK en un dispositivo real desde esta sesión: solo se
  validaron firma, manifiesto, arquitecturas (`arm64-v8a`, `armeabi-v7a`,
  `x86_64`) y assets de Flutter.

## 6. Usuarios demo

| RUT | Contraseña | Rol |
|---|---|---|
| `11111111-1` | `paciente123` | paciente |
| `12345678-5` | `admin123` | administrativo |
| `22222222-2` | `cuidador123` | cuidador |
| `33333333-3` | `familiar123` | cuidador |

El botón **Usar paciente de prueba** completa el RUT y la contraseña del primer
usuario.

## 7. Pruebas

```powershell
flutter analyze
flutter test
```

Cobertura actual (**53 pruebas** de app + 3 de contrato omitidas por defecto):

- `test/reportes_tab_test.dart`: widget de reportes (línea base 33 %, bloqueo
  sin rol), CSV y bytes PDF del cliente (6 pruebas).

- `test/api_client_test.dart`: cabeceras de idempotencia, lote FIFO, errores,
  `/health`, query de filtros de agenda, cancelar/reprogramar, PATCH de
  derivaciones e info pública (12 pruebas).
- `test/seguimiento_info_test.dart`: widgets de derivaciones/controles e
  información pública (HU-08/HU-09/HU-11) (3 pruebas).
- `test/otp_screen_test.dart`: widget OTP — rótulo/vigencia/intentos/reenvíos,
  rechazo de código corto, confirmación y reenvío (4 pruebas, P2-3).
- `test/offline_modal_test.dart`: texto exacto, rótulo, bloqueo ante toque
  externo y botón Atrás, y las tres acciones (5 pruebas).
- `test/propuestas_test.dart`: UUID v4, orden FIFO, estados y formato de fecha
  (8 pruebas).
- `test/session_test.dart`: restauración, token rechazado, modo offline y
  guardado/borrado del JWT (5 pruebas).
- `test/propuestas_almacen_test.dart`: persistencia entre reinicios, FIFO,
  conflicto con alternativas y JSON inválido (4 pruebas).
- `test/sync_service_test.dart`: offline → online, conflicto, FIFO, 401 y
  backoff ante 5xx (6 pruebas).
- `test/api_contrato_test.dart`: contrato real contra la API (se omite por
  defecto):

```powershell
flutter test test/api_contrato_test.dart --dart-define=API_E2E=true
```

## 8. Estructura

```text
lib/
├── main.dart
├── app.dart                      # tema, restauración de sesión y providers raíz
├── core/
│   ├── almacen_seguro.dart       # Keychain/Keystore/web cifrado
│   ├── api_client.dart           # HTTP, JWT, Idempotency-Key
│   ├── conectividad.dart         # connectivity_plus + GET /health
│   ├── propuestas.dart           # modelo, cola FIFO y backoff
│   ├── propuestas_almacen.dart   # persistencia cifrada de la cola
│   ├── session.dart              # login, perfil y restauración
│   └── sync_service.dart         # POST /sync/solicitudes
└── features/
    ├── auth/login_screen.dart
    ├── home/home_screen.dart     # navegación + banner + sync/reintentos
    ├── agenda/agenda_tab.dart
    ├── reserva/offline_modal.dart
    ├── reserva/conflicto_dialog.dart
    ├── otp/otp_screen.dart
    ├── citas/mis_citas_tab.dart
    ├── propuestas/propuestas_tab.dart
    ├── seguimiento/seguimiento_tab.dart  # derivaciones y controles (HU-08/HU-09)
    └── info/info_tab.dart                # información pública (HU-11)
test/
android/                          # proyecto Android (compileSdk 36, minSdk 24)
dist/                             # APK compilado
run_demo.ps1                      # gateway OTP + API + app
build_apk.ps1                     # compila y copia el APK a dist/
```

## 9. Seguridad

- La API es la única fuente de datos.
- El JWT y el perfil se guardan cifrados con `flutter_secure_storage`
  (Keychain/Keystore en móvil; almacenamiento cifrado del navegador en web).
- La cola de propuestas se guarda cifrada y nunca se rotula como «reservada».
- El código OTP no se persiste en la app ni se escribe en los logs de la API.
- El gateway local de demo escucha solo en `127.0.0.1` y guarda el código en
  `%TEMP%`, fuera del repositorio.
- No se imprimen tokens ni credenciales.
- En web, `flutter_secure_storage` requiere HTTPS o `localhost`.
- El APK permite HTTP en claro (`usesCleartextTraffic`) solo para hablar con la
  API local de la demo. Antes de publicar hay que servirla por HTTPS, quitar esa
  bandera y firmar con una clave de producción (`P4-2`).
- Con `-Lan`, la API escucha en toda la red local; úsalo solo en una red de
  confianza y nunca en producción.
