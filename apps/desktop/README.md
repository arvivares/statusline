# Statusline Desktop

Companion de bandeja para consultar cuotas en Windows, Linux y macOS. Está construido con Tauri 2, Rust y TypeScript, y comparte el lenguaje visual Still Signature de las apps móviles. La candidata 0.1.23 detecta Antigravity (solo Google) automáticamente y recupera el foco con lista de otras cuotas; Codex sigue siendo el único origen sincronizado con los móviles actuales.

## Integración

- Consulta la sesión local mediante Codex App Server y muestra límite semanal, reinicio, ventana corta y plan.
- No copia ni persiste tokens de Codex, API keys o correo.
- Source Settings detecta el Codex integrado en apps compatibles de ChatGPT/Codex en macOS y Windows o la CLI, valida codex --version y permite guardar una ruta local. La detección de escritorio en Windows está pendiente de QA en el dispositivo afectado.
- Universal Relay publica sólo el snapshot mínimo de Codex cifrado de extremo a extremo para iOS y Android, sin cambiar claves ni emparejamientos existentes.
- La candidata 0.1.23 detecta Antigravity automáticamente, prioriza Desktop en la primera detección y recuerda la fuente. Respeta selecciones y desactivaciones previas; solo muestra servicios presentes. Las rutas manuales quedan como opción avanzada. Sus lecturas, errores y ajustes son independientes de Codex. Consulta el [contrato del adaptador](../../docs/architecture/antigravity-companion.md) y las limitaciones de Windows/Linux.
- Claude Code se detecta automáticamente en macOS, Windows y Linux. Cuando existe la CLI, Companion instala de forma reversible el bridge documentado de `statusLine`, conserva y encadena la configuración existente y no lee credenciales, conversaciones ni transcripts. Si sólo está instalada la aplicación desktop, la detección permanece informativa porque no expone el payload de cuota.
- La credencial publisher y la clave AES permanecen en Keychain, Windows Credential Manager o Secret Service.
- El frontend recibe estado operacional y el vínculo de emparejamiento mientras está vigente; nunca recibe la credencial publisher.

Codex App Server continúa marcado como experimental. Una ruptura de su protocolo puede requerir actualizar el companion.

## Still Signature

La interfaz usa una superficie #181813, texto #F2F0EB y señal #EFC65A. La ventana de 340 × 500 mantiene el medidor segmentado 4:2 con el último segmento activo blanco, fuentes de sistema y estados explícitos. No hay tarjetas anidadas ni espacios reservados para servicios ausentes. Las animaciones respetan prefers-reduced-motion.

La candidata 0.1.23 recupera el foco principal y las filas abiertas de **Otras cuotas** aprobadas en Still Signature, sustituyendo las pestañas de proveedores de 0.1.22. Se puede intercambiar la ventana semanal/corta sin cambiar lo que se publica al relay. Claude Code aparece sólo cuando está detectado en el Companion de ese usuario; no se anuncia en móviles hasta que el adaptador esté incluido en el contrato móvil.

## Requisitos

1. Node.js 26.9.0 y npm 11.19.1, según `.node-version` y la [política de Node](../../docs/architecture/node-toolchain.md).
2. Rust 1.98 mediante rustup, con rustfmt y clippy.
3. Codex autenticado mediante Sign in with ChatGPT: app de escritorio compatible o CLI; consulta las limitaciones y el estado de validación abajo.
4. Los [prerrequisitos de Tauri](https://v2.tauri.app/start/prerequisites/) del sistema.
5. Un Statusline Relay local o un origen HTTPS desplegado según [SETUP.md](../../SETUP.md).

En Linux, el selector de archivos usa XDG Desktop Portal. Deben estar instalados
`xdg-desktop-portal`, un backend compatible (por ejemplo `xdg-desktop-portal-gtk`)
y `zenity`. DEB y RPM declaran estas dependencias; para AppImage deben estar
disponibles en el sistema anfitrión. La actualización a Tauri 2.13 conserva GTK 3
con bindings nuevos y GLib 0.22, y está en validación para el
[issue de seguridad #7](https://github.com/arvivares/statusline/issues/7).

Statusline busca standalone, npm, Homebrew, Volta, NVM, FNM, asdf, mise y PATH. Si la aplicación gráfica hereda un PATH incompleto, abre Source Settings y selecciona el ejecutable. STATUSLINE_CODEX_PATH permanece como override de administración.

En macOS también busca ChatGPT.app y Codex.app en `/Applications` y en la carpeta
Applications del usuario. Puedes seleccionar un paquete `.app` instalado en otra
ubicación. La [guía de origen Codex](../../docs/architecture/codex-sources.md)
describe la prioridad, las limitaciones de sesión y la prueba en un Mac sin CLI.

En Windows, el código ahora consulta los paquetes de escritorio de OpenAI
registrados para el usuario mediante `Get-AppxPackage` y busca su
`resources/codex.exe`, además de instalaciones convencionales. No necesita
administrador, no cambia el PATH ni lee credenciales. Las ubicaciones y versiones
se resuelven en cada detección. Esta mejora se incluye en la candidata `0.1.16`;
los tests de Rust y PowerShell pasaron en CI de Windows, pero sigue **pendiente
la prueba en un Windows real con solo la app de escritorio**. La guía enlazada
incluye el diagnóstico de solo lectura y la lista de comprobaciones.

## Desarrollo

```shell
. "$HOME/.cargo/env"
export STATUSLINE_RELAY_BASE_URL="http://127.0.0.1:8787"
npm ci
npm test
npm run check
npm run tauri dev
```

HTTP sólo se admite para localhost en Debug. Para builds públicos:

```shell
export STATUSLINE_RELAY_BASE_URL="https://statusline-relay.inmerzion.workers.dev"
```

En macOS funciona como agente de barra de menú: no aparece en el Dock ni en `⌘ Tab`, la ventana comienza oculta y se abre desde el icono superior. Windows espera una confirmación explícita del frontend antes de revelar y enfocar la ventana; Linux la muestra en el primer inicio. Cerrar oculta el companion sin finalizarlo; sólo **Salir** desde su menú termina el proceso. Los instaladores de Windows no inician la aplicación por defecto: el primer arranque normal debe hacerse desde Inicio o el acceso directo para no heredar el contexto transitorio del instalador.

El comportamiento común ahora oculta la ventana al perder el foco en macOS,
Windows y Linux. Un margen de 180 ms permite resolver primero un clic en la
bandeja o el retorno del foco; no pausa la sincronización ni borra el formulario.
El selector nativo de archivos conserva su ventana padre hasta seleccionar o
cancelar. La mejora está en el código, pendiente de validación visual de los
instaladores; consulta [comportamiento de ventana](../../docs/architecture/companion-window.md).

### Preview visual sin Rust

```shell
npm run dev
```

Abre http://127.0.0.1:1420/?preview=ready. También existen preview=loading, preview=empty y preview=error. Añade &panel=source o &panel=relay para abrir una superficie concreta.

Para la candidata AGY, añade `&google=ready` o `&google=unavailable`;
`&panel=google` abre sus ajustes. Estos datos son ficticios y no acceden a una cuenta.

Añade `&lang=en`, `&lang=es` o `&lang=fr-FR` para verificar idiomas en previews locales.
La app instalada siempre sigue el idioma del sistema: español o inglés, con inglés
para cualquier otro idioma. Las traducciones se mantienen en el
[catálogo compartido](../../localization/messages.json); consulta la
[guía de localización](../../docs/architecture/localization.md).

## Verificación y build

Comprobaciones rápidas:

```shell
npm test
npm run check
npm run build
npm run release:check
```

Núcleo nativo:

```shell
cargo test --manifest-path runtime-tests/Cargo.toml --locked
cargo test --manifest-path src-tauri/Cargo.toml --locked
cargo fmt --manifest-path src-tauri/Cargo.toml --all -- --check
cargo clippy --manifest-path src-tauri/Cargo.toml --all-targets --all-features --locked -- -D warnings
```

`runtime-tests` compila los módulos reales de detección, App Server, normalización
y localización sin Tauri/WebView. Es la primera comprobación nativa en equipos con
poco disco; CI la ejecuta también en macOS, Windows y Linux. No sustituye el build
completo ni la prueba física del instalador.

Bundles nativos:

```shell
npm run bundle:windows
npm run bundle:linux
npm run bundle:macos
```

Windows produce NSIS y MSI; Linux produce DEB, RPM y AppImage con firmas OpenPGP detached en builds públicos; macOS produce un DMG universal para Apple Silicon e Intel. Consulta [docs/release/desktop-installers.md](../../docs/release/desktop-installers.md).

## Estructura

- src/usage.ts: validación del contrato Rust → TypeScript.
- src/codex.ts: diagnóstico de instalación.
- src/controller.ts: concurrencia y estados de UI.
- src/relay.ts: validación del estado del relay y del vínculo v1.
- src/main.ts: binding Data Plane, QR y previews.
- src-tauri/src/app_server.rs: proceso codex app-server, JSONL y timeouts.
- src-tauri/src/codex_installation.rs: detección y validación multiplataforma.
- src-tauri/src/relay_protocol.rs: snapshot, AES-256-GCM, AAD y pairing URI.
- src-tauri/src/refresh.rs: temporizador nativo de cinco minutos y coordinación de lecturas/publicaciones, independiente de la ventana. [Política y pruebas](../../docs/architecture/synchronization.md).
- src-tauri/src/universal_relay.rs: cliente HTTPS, secure storage y StatusPublisher.
- src-tauri/src/usage.rs: normalización de cuota.
- src-tauri/src/lib.rs: bandeja, ventana, instancia única y comandos Tauri.
- scripts/check-release.mjs: preflight de release sin bundle.

Las carpetas node_modules, dist y src-tauri/target no forman parte del repositorio.
