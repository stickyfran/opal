# Opal - Localización en español
-app-name = Opal

# Barra lateral
sidebar-note-count = { $count ->
    [one] 1 nota
   *[other] { $count } notas
}
sidebar-new-note = Nueva nota
sidebar-search = Buscar notas
sidebar-journal = Nota diaria
sidebar-graph = Grafo de conocimiento
sidebar-calendar = Calendario
sidebar-bookmarks = Marcadores
sidebar-bookmarks-empty = Marca una nota o haz clic derecho para añadir un marcador
sidebar-files = Archivos
sidebar-tags = Etiquetas
sidebar-settings = Ajustes
sidebar-backlinks = Enlaces inversos
sidebar-outline = Esquema

# Barra de pestañas y común
tab-untitled = Sin título
tab-close = Cerrar pestaña
tab-close-all = Cerrar todas las pestañas

# Página de bienvenida
welcome-title = { -app-name }
welcome-subtitle = Minimalista · Local-First · Escritura pura
welcome-start = Comenzar
welcome-new-file = Nueva nota
welcome-open-file = Abrir nota
welcome-open-vault = Cambiar bóveda
welcome-recent = Notas recientes
welcome-no-recent = No hay notas recientes
welcome-shortcuts = Atajos de teclado
welcome-shortcut-palette = Paleta de comandos
welcome-shortcut-quick-open = Apertura rápida
welcome-shortcut-search = Búsqueda global
welcome-shortcut-settings = Preferencias
welcome-tips = Funciones y consejos
welcome-tip-wikilink = Usa [[Nombre de nota]] para enlazar y crear grafos bidireccionales
welcome-tip-markdown = Soporte nativo de CommonMark y GFM con vista previa en vivo
welcome-tip-local = 100 % almacenado en archivos Markdown locales, tus datos son tuyos
welcome-show-on-startup = Mostrar la página de bienvenida al iniciar

# Categorías de ajustes
settings-title = Ajustes
settings-cat-editor = Editor
settings-cat-appearance = Apariencia
settings-cat-daily = Carpetas y plantillas
settings-cat-sync = Sincronización
settings-cat-ai = IA
settings-cat-memos = Capturas y tareas
settings-cat-keymap = Atajos
settings-cat-vaults = Bóvedas
settings-cat-about = Acerca de

# Ajustes de apariencia
settings-appearance = Apariencia
settings-theme = Tema
settings-theme-desc = Elige la paleta de colores de la interfaz
theme-paper = Papel
theme-ink = Tinta
theme-moss = Musgo
theme-graphite = Grafito
theme-fog = Niebla
settings-language = Idioma
settings-language-desc = Cambia el idioma de la interfaz con recarga instantánea
settings-lang-auto = Auto / Sistema
settings-lang-es = Español
settings-lang-en = English
settings-show-left-sidebar = Mostrar barra lateral izquierda
settings-show-left-sidebar-desc = Barra lateral para el árbol de archivos, búsqueda y etiquetas
settings-show-right-panel = Mostrar panel derecho
settings-show-right-panel-desc = Panel para el esquema y los enlaces inversos

# Ajustes de fuentes
settings-theme-section = Tema e interfaz
settings-fonts-title = Fuentes y tamaños
settings-fonts-desc = Se aplica a todas las bóvedas y se refleja al instante en el editor y la interfaz
settings-font-section-family = Familias tipográficas
settings-font-section-sizing = Tamaño y espaciado
settings-ui-font = Fuente de la interfaz
settings-ui-font-desc = Tipografía para menús, barras laterales, etiquetas y botones
settings-editor-font = Fuente del editor
settings-editor-font-desc = Tipografía usada para editar y leer notas
settings-code-font = Fuente de código
settings-code-font-desc = Tipografía para bloques de código, código en línea y fórmulas
settings-editor-font-size = Tamaño de fuente del editor
settings-editor-font-size-desc = Tamaño base en el editor y lectura (los títulos escalan en proporción)
settings-code-font-size = Tamaño de fuente de código
settings-code-font-size-desc = Sigue al cuerpo al 90 %, o ajústalo de forma independiente
settings-line-height = Altura de línea
settings-line-height-desc = Multiplicador para el espacio entre líneas
settings-font-default = { $label }
settings-font-default-ui = Fuente de interfaz del sistema
settings-font-same-as-ui = Igual que la fuente de interfaz
settings-font-default-code = Fuente monoespaciada del sistema
settings-font-system-default = Predeterminada del sistema
settings-font-code-follow = Seguir cuerpo
settings-font-code-auto = Auto · { $size } px
settings-font-search-placeholder = Buscar fuentes…
settings-font-search-footer = Pulsa Enter para aplicar, Esc para cancelar
settings-font-searching = Cargando lista de fuentes…
settings-font-no-matches = No hay fuentes coincidentes
settings-font-count = { $count } fuentes en total
settings-font-more = { $count } más, escribe para filtrar
settings-font-tag-cjk = CJK
settings-font-tag-mono = Mono
settings-font-preview-title = Vista previa
settings-font-preview-meta = Cuerpo { $body } px · Línea { $lh } ({ $line } px) · Código { $code } px
settings-font-preview-heading = Ejemplo de título
settings-font-preview-body = Opal es una app de notas Markdown local-first diseñada para escribir con calma y enfoque. El veloz murciélago hindú comía feliz cardillo y kiwi 1234567890.
settings-font-reset = Restablecer

# Ajustes del editor
settings-editor = Editor
settings-live-preview = Vista previa en vivo
settings-live-preview-desc = Renderiza elementos Markdown directamente dentro del editor
settings-autoname = Nombrar nueva nota con el primer título
settings-autoname-desc = Renombra automáticamente las notas nuevas usando el primer encabezado #
settings-editor-more-note = Próximamente habrá más preferencias del editor

# Notas diarias
settings-daily-folder = Carpeta de notas diarias
settings-daily-folder-desc = Carpeta donde se crean las nuevas notas diarias
settings-daily-format = Formato de fecha
settings-daily-format-desc = Patrón de nombre para los archivos de notas diarias
settings-daily-format-preview = Vista previa del nombre
settings-daily-template = Plantilla de nota diaria
settings-daily-template-desc = Plantilla aplicada automáticamente al crear una nota diaria

# Acerca de y actualizaciones
settings-about = Acerca de y actualizaciones
update-card-title = Versión y actualizaciones
update-current-version = Versión actual
update-channel = Canal de lanzamiento
update-channel-desc = Canal estable oficial · Comprueba lanzamientos en GitHub
update-check-now = Buscar actualizaciones
update-checking = Buscando actualizaciones...
update-up-to-date = Opal está actualizado
update-available = Nueva versión disponible: v{ $version }
update-download = Descargar y actualizar
update-downloading = Descargando actualización ({ $percent }%)...
update-install = Reiniciar e instalar
update-error = Error al buscar actualizaciones: { $error }
update-ready = Nueva versión v{ $version } lista
update-ready-desc = La instalación se ejecuta en segundo plano y reinicia Opal
update-retry = Reintentar

# Barra de estado
status-source = Código fuente
status-live-preview = Vista previa
status-reading = Lectura
status-cursor = Línea { $line }, Col { $col }
status-history = Historial
status-sync-off = Sincronización desactivada
status-sync-synced = Sincronizado · { $time }
status-sync-failed = Error de sincronización
status-sync-conflicts = { $count ->
    [one] 1 conflicto
   *[other] { $count } conflictos
}
status-sync-never = Sin sincronizar aún
status-ai-off = IA desactivada
status-ai-on = IA
status-saved = Guardado
status-saving = Guardando…
status-unsaved = Sin guardar
status-save-failed = Error al guardar

# Panel derecho
panel-properties = Propiedades
panel-properties-empty = Sin propiedades
panel-outline = Esquema
panel-outline-empty = Sin esquema disponible
panel-backlinks = Enlaces inversos
panel-backlinks-empty = No hay enlaces inversos
panel-unlinked = Menciones sin enlazar
panel-unlinked-empty = No hay menciones sin enlazar
panel-link-btn = Enlazar
panel-linked-toast = Mención enlazada en "{ $note }"
panel-outgoing = Enlaces salientes
panel-outgoing-empty = Sin enlaces salientes
panel-unresolved = Enlaces sin crear
panel-unresolved-empty = Sin enlaces pendientes
panel-local-graph = Grafo
panel-local-graph-empty = Sin notas enlazadas
panel-local-graph-no-note = Sin nota activa
panel-local-graph-depth-1 = 1 salto
panel-local-graph-depth-2 = 2 saltos
panel-local-graph-open-full = Grafo completo

# Buscar y reemplazar
find-placeholder = Buscar
find-replace-placeholder = Reemplazar por
find-no-results = Sin resultados
find-replace = Reemplazar
find-replace-all = Reemplazar todo
find-case-sensitive = Mayús/minús
find-whole-word = Palabra completa
find-shortcut-hint = Enter siguiente · Esc cerrar
find-no-match-to-replace = No hay coincidencias para reemplazar
find-replaced-count = Se reemplazaron { $count } coincidencias

# Panel de búsqueda
search-placeholder = Buscar notas… tag: path: file: "frase" -excluir
search-results-count = { $count } resultados
search-add-bookmark = Guardar búsqueda
search-recent = Búsquedas recientes
search-syntax = Sintaxis de búsqueda
search-no-results = No se encontraron notas coincidentes
search-no-results-hint = Prueba otras palabras clave o quita los filtros
search-searching = Buscando…
search-indexing = Preparando índice…
search-footer-select = Seleccionar
search-footer-open = Abrir
search-footer-tab = Nueva pestaña
search-footer-close = Cerrar

# Paleta de comandos
palette-section-recent = Notas recientes
palette-section-commands = Comandos
palette-no-matches = No hay coincidencias
palette-empty-hint = Escribe para buscar entre { $count } comandos y notas
palette-footer-select = Seleccionar
palette-footer-open = Abrir
palette-footer-close = Cerrar

# Menú contextual y acciones
menu-split-right = Dividir a la derecha
menu-split-down = Dividir abajo
menu-close-split = Cerrar división
menu-close-tab = Cerrar pestaña
menu-close-other-tabs = Cerrar otras pestañas
menu-close-right-tabs = Cerrar pestañas a la derecha
menu-copy-path = Copiar ruta del archivo
menu-reveal-file = Mostrar en el explorador
menu-rename = Renombrar
menu-move-to = Mover a…
menu-bookmark-toggle = Añadir / quitar marcador
menu-delete = Eliminar
menu-new-note = Nueva nota
menu-new-folder = Nueva carpeta
menu-trash = Papelera
menu-diff = Comparar

# Marcadores
bookmark-rename-group = Renombrar grupo
bookmark-rename = Renombrar marcador
bookmark-move-up = Subir
bookmark-move-down = Bajar
bookmark-move-to-group = Mover a grupo…
bookmark-ungroup = Sacar del grupo
bookmark-remove-group = Eliminar grupo
bookmark-remove = Quitar marcador

# Atajos de teclado
keymap-search-placeholder = Buscar atajos…
keymap-reset-all = Restablecer todos
keymap-reset-all-confirm-title = Restablecer todos los atajos
keymap-reset-all-confirm-desc = Todos los atajos volverán a sus valores predeterminados. Se perderán los atajos personalizados.
keymap-reset-all-confirm-btn = Restablecer predeterminados
keymap-no-matches = No se encontraron comandos
keymap-reserved-title = Teclas de edición de texto (reservadas)
keymap-reserved-desc = Estas teclas están reservadas para editar texto y no se pueden reasignar.
keymap-capturing = Pulsa el nuevo atajo…
keymap-unbound = Sin asignar
keymap-edit = Editar
keymap-cancel = Cancelar
keymap-reset = Restablecer
keymap-capture-hint = Esc para cancelar · Retroceso para quitar

# Diario y plantillas
settings-daily-format-example = Ejemplo: { $example }
settings-daily-note-hint = Las notas diarias existentes no se renombrarán; la nueva configuración solo afecta a las que se creen después.
settings-template-folder = Carpeta de plantillas
settings-template-folder-desc = Carpeta desde donde se leen las plantillas, relativa a la raíz de la bóveda
settings-template-builtin = Plantilla integrada
settings-template-change = Cambiar

# Sincronización
sync-backend = Backend de almacenamiento
sync-connection = Conexión
sync-server-addr = Dirección del servidor
sync-server-addr-desc-s3 = Empieza con http:// o https://; para RustFS / MinIO introduce su URL
sync-server-addr-desc-dav = Dirección raíz WebDAV, p. ej. https://dav.example.com/dav
sync-region = Región
sync-region-desc = Los servicios compatibles suelen usar us-east-1
sync-bucket = Bucket
sync-bucket-desc = Debe existir previamente en el servidor
sync-bucket-placeholder = Nombre del bucket
sync-prefix = Prefijo de ruta
sync-prefix-desc = Carpeta dentro del bucket para esta bóveda; por defecto jiyue/<bóveda>/ si está vacía
sync-access-key-id = Access Key ID
sync-access-key-id-desc = Identificador de clave de acceso
sync-secret-access-key = Secret Access Key
sync-secret-desc = Se guarda en texto plano en credentials.toml, nunca dentro de la bóveda
sync-path-style = Direccionamiento path-style
sync-path-style-desc = Suele ser necesario en servicios autohospedados como RustFS y MinIO
sync-username = Usuario
sync-username-desc = Cuenta WebDAV
sync-password = Contraseña
sync-dav-root = Directorio remoto
sync-dav-root-desc = Carpeta donde se guarda esta bóveda
sync-auto-sync-section = Sincronización automática
sync-enable = Activar sincronización
sync-enable-desc = Desactivada no se conecta al remoto; pulsa Guardar ajustes tras modificar
sync-periodic = Sincronización periódica
sync-periodic-desc = Sincroniza automáticamente a intervalos fijos
sync-interval = Intervalo de sincronización
sync-interval-desc = Usado en la sincronización periódica
sync-on-save = Sincronizar al guardar
sync-on-save-desc = Espera brevemente tras guardar una nota antes de sincronizar
sync-debounce = Tiempo de espera
sync-debounce-desc = Espera tras el último guardado
sync-on-start = Sincronizar al iniciar
sync-on-start-desc = Sincroniza una vez al abrir la bóveda
sync-on-exit = Sincronizar al salir
sync-on-exit-desc = Sincroniza una vez antes de cerrar la ventana (máximo 8 s)
sync-device-name = Nombre del dispositivo
sync-device-name-desc = Identificador usado en copias de conflicto
sync-device-name-placeholder = Nombre del dispositivo
sync-ignore-rules = Reglas de exclusión
sync-ignore-desc = Una por línea, p. ej. *.tmp, drafts/, combinadas con las reglas integradas
sync-test-connection = Probar conexión
sync-sync-now = Sincronizar ahora
sync-save-settings = Guardar ajustes
sync-danger-zone = Zona peligrosa
sync-reset-state = Restablecer estado de sincronización
sync-reset-state-desc = Elimina .jiyue/sync/ (registros base, conflictos, ID). La próxima sincronización volverá a comparar local y remoto.
sync-reset-btn = Restablecer
sync-secret-unsaved = Sin guardar
sync-secret-saved-plain = { $masked } (guardado, texto plano)
sync-time-10s = 10s
sync-time-30s = 30s
sync-time-1m = 1m
sync-time-5m = 5m
sync-time-15m = 15m
sync-presets = Preajustes rápidos
sync-presets-desc = Rellena automáticamente el endpoint y opciones para proveedores populares
sync-e2ee-section = Cifrado de extremo a extremo (E2EE)
sync-e2ee-enable = Cifrado del lado del cliente
sync-e2ee-enable-desc = Cifra el contenido con XChaCha20-Poly1305 antes de subir; los objetos en texto plano siguen siendo legibles
sync-e2ee-passphrase = Frase de contraseña
sync-e2ee-passphrase-desc = Todos los dispositivos deben usar exactamente la misma frase; admite env: o cmd:
sync-e2ee-passphrase-placeholder = Introduce la frase de cifrado
sync-e2ee-warning = Aviso: La frase se guarda solo en este dispositivo. Si la pierdes y no queda copia, los datos remotos cifrados no podrán recuperarse.

# Ajustes de IA
ai-enable = Activar funciones de IA
ai-enable-desc = Desactivado por defecto. Se te informará qué contenido se enviará antes del primer uso.
ai-providers = Proveedores
ai-no-providers-hint = Aún no hay proveedores. Compatible con APIs OpenAI y Anthropic; las claves se guardan en credentials.toml.
ai-add-provider = Añadir proveedor
ai-edit-provider = Editar proveedor
ai-chat-service = Servicio de chat
ai-add-service-first = Añade primero un proveedor
ai-embed-service = Servicio de embeddings (búsqueda vectorial, opcional)
ai-do-not-use = No usar
ai-excluded-folders = Carpetas excluidas
ai-excluded-tags = Etiquetas excluidas
ai-exclusions-desc = Estas notas no se enviarán a ningún modelo ni se indexarán; sus acciones de IA quedarán desactivadas.
ai-none = (Ninguna)
ai-example-folder = p. ej. Privado/Diario
ai-example-tag = p. ej. secreto
ai-folder-relative-hint = p. ej. Privado/Diario (relativa a la raíz de la bóveda)
ai-add-btn = Añadir
ai-vector-index = Índice vectorial
ai-index-desc = Cada nota se divide en fragmentos de ~800 palabras para generar embeddings con tu proveedor. Se guarda en .jiyue/index.
ai-rebuild-index = Reconstruir índice vectorial
ai-privacy = Privacidad
ai-privacy-desc = Siempre se muestra una vista previa antes de enviar. Las claves API se guardan solo en credentials.toml en tu carpeta personal.
ai-key-saved = Guardada en credentials.toml
ai-key-unset = Sin clave configurada
ai-key-reading = Comprobando clave…
ai-edit-btn = Editar
ai-name = Nombre
ai-kind = Tipo de API
ai-base-url = URL base
ai-chat-model = Modelo de chat
ai-embed-model = Modelo de embeddings (opcional)
ai-api-key = Clave API
ai-key-hint-saved = Guardada en credentials.toml (déjalo vacío para mantenerla)
ai-key-hint-unsaved = Se guardará en credentials.toml al escribirla (texto plano)
ai-save-btn = Guardar
ai-cancel-btn = Cancelar
ai-test-btn = Probar conexión
ai-testing = Probando conexión…
ai-test-ok = Conexión correcta

# Atajos reservados
keymap-reserved-conflict-prefix = Tecla de edición
keymap-reserved-select-all = Seleccionar todo
keymap-reserved-copy = Copiar
keymap-reserved-cut = Cortar
keymap-reserved-paste = Pegar
keymap-reserved-undo = Deshacer
keymap-reserved-redo = Rehacer
keymap-reserved-move-left = Mover cursor a la izquierda
keymap-reserved-move-right = Mover cursor a la derecha
keymap-reserved-move-up = Mover cursor arriba
keymap-reserved-move-down = Mover cursor abajo
keymap-reserved-select-left = Seleccionar a la izquierda
keymap-reserved-select-right = Seleccionar a la derecha
keymap-reserved-select-up = Seleccionar arriba
keymap-reserved-select-down = Seleccionar abajo
keymap-reserved-word-left = Mover palabra a la izquierda
keymap-reserved-word-right = Mover palabra a la derecha
keymap-reserved-select-word = Seleccionar palabra
keymap-reserved-line-start = Inicio de línea
keymap-reserved-line-end = Fin de línea
keymap-reserved-select-line-start = Seleccionar hasta el inicio
keymap-reserved-select-line-end = Seleccionar hasta el fin
keymap-reserved-doc-start = Inicio del documento
keymap-reserved-doc-end = Fin del documento
keymap-reserved-select-doc-start = Seleccionar hasta el inicio del documento
keymap-reserved-select-doc-end = Seleccionar hasta el fin del documento
keymap-reserved-page-up = Página arriba
keymap-reserved-page-down = Página abajo
keymap-reserved-select-page-up = Seleccionar página arriba
keymap-reserved-select-page-down = Seleccionar página abajo
keymap-reserved-del-prev-char = Borrar carácter anterior
keymap-reserved-del-next-char = Borrar carácter siguiente
keymap-reserved-del-prev-word = Borrar palabra anterior
keymap-reserved-del-next-word = Borrar palabra siguiente
keymap-reserved-line-break = Salto de línea
keymap-reserved-indent = Indentar
keymap-reserved-outdent = Quitar sangría
keymap-reserved-close-cancel = Cerrar o cancelar
keymap-reserved-move-line-up = Mover línea arriba
keymap-reserved-move-line-down = Mover línea abajo
keymap-reserved-dup-line = Duplicar línea

# Bóvedas
settings-vault-name = Nombre de la bóveda
settings-vault-name-desc = Se muestra en la barra lateral, título de ventana y bóvedas recientes
settings-vault-rename = Renombrar
settings-vault-path = Ubicación de la bóveda
settings-vault-path-desc = Directorio donde se almacena esta bóveda (pasa el cursor para ver la ruta completa)
settings-vault-note-count = Cantidad de notas
settings-vault-note-count-desc = Archivos Markdown en esta bóveda
settings-vault-tag-count = Cantidad de etiquetas
settings-vault-tag-count-desc = Etiquetas distintas en todas las notas
settings-vault-reveal = Mostrar en el explorador
settings-vault-copy-path = Copiar ruta
settings-vault-open-other = Abrir otra bóveda…
settings-vault-new = Nueva bóveda…
settings-vault-rename-folder = Renombrar carpeta…
settings-vault-recent-title = Bóvedas recientes
settings-vault-recent-empty = Aún no hay bóvedas recientes
settings-vault-badge-current = Actual
settings-vault-badge-missing = Carpeta no encontrada
settings-vault-open = Abrir
settings-vault-remove = Quitar
chooser-title = Opal
chooser-subtitle = Elige una bóveda para empezar. Tus notas son archivos Markdown planos guardados en una carpeta.
chooser-open-vault = Abrir bóveda…
chooser-sample-vault = Usar bóveda de ejemplo

# Capturas y tareas (Memos)
sidebar-memos = Capturas y tareas
memos-title = Capturas y tareas
memos-tab-todos = Tareas
memos-tab-all = Capturas
memos-placeholder = Captura rápida o tarea...
memos-btn-send = Guardar
memos-btn-refresh = Actualizar
memos-empty-todos = No hay tareas pendientes
memos-empty-all = Aún no hay capturas
memos-insert-note = Insertar en la nota activa
memos-append-daily = Añadir a la nota diaria
memos-copy = Copiar contenido
memos-not-configured = Memos remoto no configurado
memos-configure-hint = Opcionalmente activa la sincronización con Memos en Ajustes
memos-status-syncing = Sincronizando...
memos-status-error = Error de sincronización
memos-toast-created = Captura guardada
memos-toast-inserted = Insertado en la nota activa
memos-toast-appended = Añadido a la nota diaria
settings-memos-title = Capturas y tareas
settings-memos-desc = Capturas y tareas locales en Markdown con sincronización opcional a Memos
settings-memos-enabled = Activar sincronización remota con Memos
settings-memos-url = URL del servidor
settings-memos-url-placeholder = https://memos.example.com
settings-memos-token = Token de acceso
settings-memos-token-placeholder = Generado en Memos → Ajustes → Tokens de acceso
settings-memos-interval = Intervalo de sincronización (segundos, 0 manual)

# Estilos de interfaz y modo Zen
ui-style-paper-float = Papel flotante
ui-style-paper-float-desc = Lienzo suave con hoja flotante redondeada, divisores discretos, cambio de modo superior y bloques sin borde.
ui-style-minimal = Lector minimalista
ui-style-minimal-desc = Oculta el riel izquierdo con tarjeta flotante y lienzo despejado para leer y escribir sin distracciones.
ui-style-classic = Banco clásico
ui-style-classic-desc = Mantiene el diseño clásico de tres paneles, bordes nítidos de 1px, tablas en cuadrícula y selector inferior.
toast-ui-style-switched = Estilo cambiado: { $style }
toast-editor-font-size = Tamaño de fuente del editor: { $size } px
settings-ui-style = Estilo de interfaz
settings-ui-style-desc = Elige la estructura de la interfaz independientemente del tema de color
settings-open-style-guide = Guía de estilo…
onboarding-style-title = Elige el estilo de tu interfaz
onboarding-style-subtitle = Haz clic en una tarjeta para previsualizar. Puedes cambiarlo en cualquier momento en Ajustes → Apariencia.
onboarding-style-recommended = Recomendado
onboarding-style-theme-hint = Tema:
onboarding-style-confirm = Empezar
mode-short-source = Código
mode-short-live = Vivo
mode-short-read = Lectura
status-word-count = { $count } palabras
status-selected-words = { $selected } / { $total } palabras
status-read-minutes = ~{ $minutes } min de lectura
status-read-less-than-min = < 1 min de lectura
zen-mode = Modo Zen
zen-exit = Salir de Zen

# Ajustes extendidos
settings-cat-desc-editor = Configura vista previa, autonumerado, reglas de adjuntos y atajos de edición
settings-cat-desc-appearance = Personaliza estilo de interfaz, tema, idioma y tipografía
settings-cat-desc-daily = Organiza carpetas para notas diarias, capturas, tareas, plantillas y adjuntos
settings-cat-desc-sync = Configura sincronización cifrada S3 o WebDAV, automatización y exclusiones
settings-cat-desc-ai = Gestiona proveedores de chat y embeddings, exclusiones e índice vectorial local
settings-cat-desc-memos = Configura capturas y tareas locales con sincronización opcional a Memos
settings-cat-desc-keymap = Busca y personaliza atajos de teclado con detección de conflictos y reinicio rápido
settings-cat-desc-vaults = Consulta métricas de la bóveda, renombra carpetas y cambia entre bóvedas recientes
settings-cat-desc-about = Consulta la versión, actualizaciones y garantía local-first
settings-mobile-qr-sync = Sincronización QR móvil
settings-editor-writing = Escritura y nombres
settings-editor-attachments = Adjuntos
settings-editor-attach-row = Adjuntos y pegado de imágenes
settings-editor-attach-desc = Configura dónde se guardan y organizan las imágenes pegadas y los adjuntos
settings-editor-attach-btn = Configurar reglas…
settings-editor-shortcuts-hint = Consejo: Pulsa Ctrl+M para alternar Código / Vivo / Lectura, Ctrl+Shift+M para Lectura o Alt+Z para Modo Zen.
settings-daily-inbox-folder = Carpeta de capturas / buzón
settings-daily-inbox-folder-desc = Carpeta para capturas rápidas y notas fugaces (aplica plantilla de captura)
settings-daily-todo-folder = Carpeta de listas de tareas
settings-daily-todo-folder-desc = Carpeta para notas dedicadas a tareas (aplica plantilla de tareas)
settings-daily-attach-folder = Carpeta de adjuntos
settings-daily-attach-folder-desc = Carpeta destino al pegar capturas de pantalla o soltar imágenes y archivos
settings-daily-init-templates-btn = Generar plantillas estándar
settings-daily-standard-templates = Plantillas estándar
settings-daily-standard-templates-desc = Crea Daily.md / Todo.md / Capture.md en la carpeta de plantillas (admite {"{{date}} {{time}} {{weekday}} {{cursor}}"}, nunca sobrescribe)
settings-daily-section-dirs = Directorios principales
settings-daily-section-templates = Plantillas y formato de fecha
settings-about-brand = Opal
settings-about-subtitle = App de notas Markdown local-first construida con GPUI
settings-about-updates = Actualizaciones
settings-about-local-first = Garantía Local-First: Todas tus notas viven en archivos Markdown planos en tu equipo y funcionan sin conexión. Tus datos siempre son tuyos.
sync-backend-desc = Elige almacenamiento compatible con S3 o protocolo WebDAV
sync-unsaved-changes = Cambios sin guardar
ai-model-assignment = Asignación de modelos
ai-privacy-exclusions = Privacidad y exclusiones
memos-capture-mode = Modo de almacenamiento de capturas
memos-capture-mode-desc = Destino local en Markdown para capturas rápidas y tareas; funciona sin conexión
memos-todo-scope = Alcance de búsqueda de tareas
memos-todo-scope-desc = Escanea por defecto notas diarias, buzón y tareas para evitar ruido de archivos archivados
memos-local-workflow = Flujo local
memos-remote-enhancement = Mejora remota con Memos (opcional)
memos-badge-enabled = Activado
memos-badge-local-only = Desactivado · Solo local
settings-vault-current-title = Bóveda actual
settings-autosave-hint = Los cambios se guardan automáticamente
settings-done = Listo

# Vista previa en vivo (imágenes y embeds)
live-image-error = No se pudo mostrar la imagen
live-image-not-found = Imagen no encontrada: { $name }
live-image-loading = Cargando imagen…
live-image-waiting = Esperando imagen…
live-image-remote-failed = Error al cargar imagen remota
live-embed-no-heading = No se encontró el encabezado referenciado
live-embed-no-block = No se encontró el bloque referenciado
live-embed-missing-note = Nota no encontrada: { $name }
live-embed-truncated = … más líneas omitidas
live-embed-empty = (nota vacía)
live-note-untitled = Sin título { $count }
live-recovery-title = Opal no se cerró correctamente la última vez
live-history-busy = La base de historial está siendo usada por otra ventana o proceso de Opal. Cierra la otra instancia y vuelve a abrir la bóveda.
