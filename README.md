<div align="center">

<img src="docs/images/logo.png" width="112" alt="Icono de Opal">

# Opal

**Una aplicación de notas Markdown local-first: escritorio (Windows / macOS / Linux) construida de forma nativa con Rust + GPUI, y Android con Flutter compartiendo el núcleo en Rust.**
Las notas son simples archivos `.md` dentro de la carpeta que elijas.

[Español](README.md) | [English](README.en.md)

[![CI](https://github.com/stickyfran/opal/actions/workflows/ci.yml/badge.svg)](https://github.com/stickyfran/opal/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/stickyfran/opal)](https://github.com/stickyfran/opal/releases/latest)
[![Licencia: MIT OR Apache-2.0](https://img.shields.io/badge/licencia-MIT%20OR%20Apache--2.0-blue.svg)](#licencia)
[![Plataformas: Windows | macOS | Linux | Android](https://img.shields.io/badge/plataformas-Windows%20%7C%20macOS%20%7C%20Linux%20%7C%20Android-lightgrey.svg)](https://github.com/stickyfran/opal/releases/latest)
![Rust 1.99.1](https://img.shields.io/badge/Rust-1.99.1-orange.svg)

<img src="docs/images/hero-ink.png" alt="Vista previa en vivo de Opal: tablas, callouts, barra lateral y panel derecho" width="860">

<img src="docs/images/demo.gif" alt="Demostración de Opal: vista previa en vivo, escritura, menú slash, búsqueda y grafo" width="860">

</div>

## Acerca de Opal

**Opal** es un fork de `limitcool/jiyue` renombrado y adaptado al español e inglés, con renderizado estilo Obsidian (imágenes, tablas, enlaces con confirmación / `Shift + clic` y más) y paridad de funciones tanto en escritorio como en Android.

## Por qué Opal

- **Local-first.** Cada nota es un archivo `.md` en una carpeta normal. Sin cuentas, sin bases de datos cerradas ni formatos propietarios. Aunque dejes de usar Opal, tus notas siguen ahí listas para abrirse.
- **Compatible con bóvedas de Obsidian.** Abre directamente cualquier carpeta de bóveda existente. Reconoce `[[enlaces internos]]`, `![[incrustaciones]]`, `^referencias de bloque` y propiedades YAML sin leer ni modificar `.obsidian`.
- **Experiencia nativa multiplataforma.** La interfaz de escritorio usa GPUI (el framework acelerado por GPU de Zed) en un único ejecutable nativo sin navegador embebido; el cliente Android usa Flutter y comparte el núcleo en Rust mediante `jiyue-ffi` y el sistema de tokens `design/tokens.json`.
- **Interfaz en español e inglés.** Cambio instantáneo entre Español e English desde los ajustes de apariencia, tanto en escritorio como en Android.

## Funcionalidades

### Escritura

- **Vista previa en vivo.** Las notas se muestran renderizadas. La línea donde está el cursor muestra el código Markdown y el resto oculta los marcadores. Abajo puedes alternar entre *Código fuente*, *Vista previa en vivo* y *Lectura*.
- **Bloques renderizados.** Tablas tipo grid, callouts (nota, consejo, advertencia, peligro y plegables), bloques de código con botón de copiar, listas de tareas, imágenes, incrustaciones de notas y notas al pie.
- **Imágenes y enlaces estilo Obsidian.** Haz clic en una imagen para seleccionarla con barra de herramientas flotante (redimensionar `Auto / 250 / 450 / 650`, editar el código desde un menú desplegable, copiar o eliminar). Al hacer clic en un enlace se muestra un popup de confirmación con opción de copiar/abrir, y `Shift + clic` abre directamente el enlace o nota.
- **Fórmulas y diagramas.** Fórmulas LaTeX (en línea y en bloque) y diagramas Mermaid (flujo y secuencia) sin depender de un navegador.
- **Menú slash (`/`).** Escribe `/` para insertar encabezados, listas, tareas, citas, separadores, bloques de código, tablas, callouts, enlaces, notas al pie, imágenes, fórmulas, diagramas Mermaid, fechas, plantillas y propiedades.
- **Propiedades.** El frontmatter YAML se muestra en el panel derecho como propiedades editables.

### Gestión del conocimiento

- **Enlaces dobles y backlinks.** Enlaces `[[Nombre de nota]]` con lista de backlinks, menciones no enlazadas y esquema de encabezados en el panel derecho.
- **Grafo de conocimiento.** Visualiza tus notas y sus conexiones, filtra por etiquetas y oculta notas huérfanas (`Ctrl+G`).
- **Zoom en el grafo.** La rueda del ratón hace zoom centrado en el cursor; los botones permiten acercar, alejar o ajustar a la vista.
- **Etiquetas.** Las etiquetas del cuerpo o propiedades aparecen en la barra lateral con su contador.
- **Notas diarias y calendario.** `Ctrl+Shift+D` abre la nota diaria de hoy, con calendario en la barra lateral y navegación entre días.
- **Tareas y Memos.** Resumen de tareas de la bóveda e integración con Memos autoalojados con filtro por etiquetas, envío rápido e inserción en la nota actual.
- **Plantillas.** Inserta plantillas en una nota o crea notas nuevas a partir de una plantilla.
- **Marcadores.** Marca notas o encabezados para acceder rápidamente desde la barra lateral.
- **Herramientas extra.** Tablero Kanban, tarjetas de repaso (flashcards), estadísticas de la bóveda (insights), linter Markdown, compositor de notas, papelera, espacios de trabajo, lienzo (canvas), dibujo y modo presentación de diapositivas.

### Búsqueda y navegación

- **Búsqueda de texto completo** (`Ctrl+Shift+F`) en toda la bóveda, con frases `"..."`, exclusiones `-palabra`, `OR` y filtros `tag:`, `path:`, `file:` y `title:`.
- **Rendimiento en bóvedas grandes.** Índice incremental en segundo plano y virtualización del árbol de archivos.
- **Buscar y reemplazar** (`Ctrl+F`, `Ctrl+H`) en la nota actual.
- **Cambio rápido** (`Ctrl+K`) y **paleta de comandos** (`Ctrl+P`).
- **Pestañas y vista dividida.** Abre varias notas en pestañas o divide el panel en paralelo (`Ctrl+\`).
- **Selección múltiple en el árbol de archivos.** `Ctrl + clic` y `Shift + clic` para mover o eliminar varios elementos.
- **Atrás y adelante.** `Alt+Left` y `Alt+Right`, o botones laterales del ratón.

### Seguridad e historial

- **Guardado atómico.** Escribe primero en un archivo temporal y luego reemplaza el original para evitar corrupción.
- **Recuperación tras fallos.** Los cambios sin guardar se resguardan en copias de recuperación; los logs se guardan en `.jiyue/crash.log`.
- **Historial local de versiones.** Cada guardado conserva una versión en `.jiyue/history` con comparación de diferencias y restauración.
- **Papelera.** Las notas eliminadas se mueven a `.trash` y pueden restaurarse.
- **Exportación.** Exporta una nota como HTML independiente o la bóveda completa como sitio HTML estático.

### Funciones opcionales (desactivadas por defecto)

- **Asistente de sincronización (Git / WebDAV / S3).** Sincroniza o importa una bóveda externa mediante Git o WebDAV, o con un bucket compatible con S3 (con fusión a tres vías y copias de conflicto). En ajustes también puedes generar un código QR para configurar Android. Ver [docs/sync.md](docs/sync.md).
- **Asistente de IA (tu propia clave API).** Compatible con OpenAI y Anthropic, con chat en barra lateral y acciones sobre la selección (`Ctrl+J`). Las claves se guardan localmente en `credentials.toml`. Ver [docs/ai.md](docs/ai.md).

### Apariencia y atajos

- **16 temas y 8 colores de acento** (incluyendo Paper, Ink, Moss, Graphite, Fog, Catppuccin, Nord, Dracula, Gruvbox, Tokyo Night, Solarized, One Dark y GitHub).
- **Cambio de idioma en vivo.** Alterna entre Automático, Español (`es-ES`) e English (`en-US`).
- **Fuentes y tamaños.** Configura de forma independiente las fuentes de interfaz, editor y código, además de tamaño e interlineado.
- **Atajos personalizables.** Modifica el atajo de cualquier comando desde Ajustes. Ver [docs/shortcuts.md](docs/shortcuts.md).

## Instalación

- **Windows 10 y 11 (x64 / ARM64):** descarga el instalador MSI o la versión portable ZIP desde [Releases](https://github.com/stickyfran/opal/releases/latest).
- **macOS (Apple Silicon e Intel):** descarga el `.dmg` desde [Releases](https://github.com/stickyfran/opal/releases/latest) y arrastra la app a *Aplicaciones*.
- **Linux (x86_64 / ARM64):** descarga el paquete `.deb` o el `AppImage` (`chmod +x` para ejecutar) desde [Releases](https://github.com/stickyfran/opal/releases/latest). Consulta [docs/ci.md](docs/ci.md) para compilar desde el código fuente.
- **Android (ARM64 / ARMv7 / x86_64):** descarga `Opal-<version>-android.apk` o `Opal-<version>-android-foss.apk` desde [Releases](https://github.com/stickyfran/opal/releases/latest). Más detalles en [mobile/README.md](mobile/README.md).

## Inicio rápido

```bash
opal --vault "/ruta/a/tu/boveda"
```

- `--vault <carpeta>` abre una bóveda (si no existe, la crea).
- Sin `--vault`, Opal abre la última bóveda utilizada o muestra el selector la primera vez.
- `Ctrl+N` nueva nota, `Ctrl+K` abrir nota, `Ctrl+Shift+D` nota diaria de hoy, `Ctrl+S` guardar.

Parámetros opcionales: `--theme <nombre>` y `--open <vista>` (por ejemplo `palette`, `settings`, `graph`).

## Compilar desde el código fuente

Requiere la toolchain de Rust indicada en [rust-toolchain.toml](rust-toolchain.toml) (1.99.1).

```bash
cargo run --release -p jiyue -- --vault "/ruta/a/tu/boveda"
```

En Linux, los paquetes del sistema usados por CI están listados en [docs/ci.md](docs/ci.md#linux-system-packages). Para compilar la app de Android (Flutter + `jiyue-ffi`), consulta [mobile/README.md](mobile/README.md).

## Atajos de teclado

Estos son los valores por defecto (todos editables en *Ajustes → Atajos*, `Ctrl+,`). Lista completa en [docs/shortcuts.md](docs/shortcuts.md).

| Acción | Atajo |
| --- | --- |
| Cambio rápido | `Ctrl+K` (o `Ctrl+O`) |
| Paleta de comandos | `Ctrl+P` |
| Nueva nota / Nota diaria | `Ctrl+N` / `Ctrl+Shift+D` |
| Guardar | `Ctrl+S` |
| Buscar en la bóveda | `Ctrl+Shift+F` |
| Buscar / Reemplazar en la nota | `Ctrl+F` / `Ctrl+H` |
| Grafo de conocimiento | `Ctrl+G` |
| Alternar barra lateral | `Ctrl+B` |
| Dividir a la derecha | `Ctrl+\` |
| Cambiar tema | `Ctrl+T` |
| Ajustes | `Ctrl+,` |
| Panel de IA / Acción sobre selección | `Ctrl+Shift+A` / `Ctrl+J` |

## Datos y privacidad

- Tus notas son archivos `.md` normales dentro de la carpeta de la bóveda. Opal guarda sus metadatos internos en `.jiyue/`.
- `.jiyue` contiene el índice de búsqueda (`index/`), historial local (`history/`), copias de recuperación (`recovery/`), log de fallos (`crash.log`), configuración y estado de sincronización (`sync/`). Las notas eliminadas van a `.trash/`.
- Las contraseñas y claves API se guardan en `credentials.toml` dentro del directorio de configuración del usuario (nunca dentro de la bóveda ni sincronizadas). Ver [docs/configuration.md](docs/configuration.md).
- Solo se usa red si activas sincronización o IA. No hay telemetría ni envío automático de reportes de fallos.

## Configuración

Los ajustes se guardan en archivos TOML (`config.toml`, `state.toml` y `.jiyue/config.toml`). Ver [docs/configuration.md](docs/configuration.md).

## Contribuir

Consulta [CONTRIBUTING.md](CONTRIBUTING.md) para compilación, pruebas y estructura del repositorio. Reporta problemas de seguridad de forma privada siguiendo [SECURITY.md](SECURITY.md).

## Licencia

Opal tiene doble licencia bajo [MIT License](LICENSE-MIT) o [Apache License 2.0](LICENSE-APACHE), a tu elección. Los avisos de terceros están en [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Agradecimientos

Basado en [`limitcool/jiyue`](https://github.com/limitcool/jiyue) y en proyectos open source como:

- GPUI, del editor [Zed](https://github.com/zed-industries/zed).
- [tantivy](https://github.com/quickwit-oss/tantivy), motor de búsqueda de texto completo.
- [opendal](https://github.com/apache/opendal), capa de almacenamiento S3 y WebDAV.
- [pulldown-cmark](https://github.com/pulldown-cmark/pulldown-cmark), parser Markdown.
- mermaid-rs-renderer y latex-rust.
- [similar](https://github.com/mitsuhiko/similar), [toml](https://github.com/toml-rs/toml), [toml_edit](https://github.com/toml-rs/toml) y [notify](https://github.com/notify-rs/notify).
- [Tabler Icons](https://tabler.io/icons) (licencia MIT).
