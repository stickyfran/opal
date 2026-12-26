import '../services/i18n.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';
import '../bridge/vault_service.dart';
import '../models/note.dart';
import '../services/markdown_linter.dart';
import '../services/markdown_preprocess.dart';
import '../services/platform_bridge.dart';
import '../theme/jiyue_theme.dart';
import '../theme/theme_provider.dart';
import '../widgets/ai_polish_sheet.dart';
import '../widgets/jiyue_controls.dart';
import '../widgets/jiyue_icon.dart';
import '../widgets/note_composer_sheet.dart';
import 'editor_page.dart';
import 'flashcards_page.dart';
import 'kanban_page.dart';
import 'slides_page.dart';
import 'trash_page.dart';

class _OutlineHeading {
  final int level;
  final String text;
  final int lineIndex;

  const _OutlineHeading({
    required this.level,
    required this.text,
    required this.lineIndex,
  });
}

class ReaderPage extends StatefulWidget {
  final String notePath;
  final ThemeProvider themeProvider;
  final VaultService vaultService;

  const ReaderPage({
    super.key,
    required this.notePath,
    required this.themeProvider,
    required this.vaultService,
  });

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final ScrollController _scrollController = ScrollController();

  late String _currentPath;
  NoteDetail? _note;
  List<NoteSummary> _vaultNotes = const [];
  bool _loading = true;
  bool _isBookmarked = false;

  @override
  void initState() {
    super.initState();
    _currentPath = widget.notePath;
    _loadNote();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadNote() async {
    final note = await widget.vaultService.getNote(_currentPath);
    final notes = await widget.vaultService.listNotes();
    if (mounted) {
      setState(() {
        _note = note;
        _vaultNotes = notes;
        _isBookmarked =
            note != null && widget.vaultService.isBookmarked(note.path);
        _loading = false;
      });
    }
  }

  String _breadcrumbText() {
    final vault = widget.vaultService.vaultName;
    final clean = (_note?.path ?? _currentPath).replaceAll('\\', '/');
    final slash = clean.lastIndexOf('/');
    if (slash <= 0) return vault;
    final folder = clean.substring(0, slash).split('/').join(' / ');
    return '$vault / $folder';
  }

  List<_OutlineHeading> _extractHeadings(String content) {
    final lines = content.split('\n');
    final headings = <_OutlineHeading>[];
    var inFence = false;

    for (var i = 0; i < lines.length; i++) {
      final trimmed = lines[i].trimLeft();
      if (trimmed.startsWith('```') || trimmed.startsWith('~~~')) {
        inFence = !inFence;
        continue;
      }
      if (inFence) continue;
      final match = RegExp(r'^(#{1,6})\s+(.+?)\s*#*\s*$').firstMatch(trimmed);
      if (match != null) {
        headings.add(
          _OutlineHeading(
            level: match.group(1)!.length,
            text: match.group(2)!.trim(),
            lineIndex: i,
          ),
        );
      }
    }
    return headings;
  }

  Future<void> _openEditor() async {
    if (_note == null) return;
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditorPage(
          notePath: _note!.path,
          initialContent: _note!.content,
          themeProvider: widget.themeProvider,
          vaultService: widget.vaultService,
        ),
      ),
    );
    if (updated == true) {
      _loadNote();
    }
  }

  Future<void> _toggleBookmark() async {
    if (_note == null) return;
    final added = await widget.vaultService.toggleBookmark(_note!.path);
    if (!mounted) return;
    setState(() => _isBookmarked = added);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(added ? tr('Añadida a marcadores', 'Bookmarked') : tr('Quitada de marcadores', 'Bookmark removed'))),
    );
  }

  Future<void> _openLinkedTarget(String rawTarget) async {
    var trimmed = rawTarget.trim();
    if (trimmed.isEmpty || _note == null) return;

    // Decode our internal wikilink:// scheme produced by MarkdownPreprocessor.
    if (trimmed.startsWith('wikilink://')) {
      final encoded = trimmed.substring('wikilink://'.length);
      try {
        trimmed = Uri.decodeComponent(encoded).trim();
      } catch (_) {
        trimmed = encoded.trim();
      }
      if (trimmed.isEmpty) return;
      // Same-note heading jump (e.g. from [TOC]) stays instant.
      if (trimmed.startsWith('#')) {
        _scrollToHeading(trimmed.substring(1));
        return;
      }
    }

    // Bare www. autolink
    if (trimmed.toLowerCase().startsWith('www.')) {
      trimmed = 'https://$trimmed';
    }

    final lower = trimmed.toLowerCase();
    final isExternal = lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('mailto:');

    // Show clickable popup before opening (parity with Desktop link popup).
    final colors = widget.themeProvider.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => JiyueDialog(
        colors: colors,
        icon: 'link',
        title: isExternal
            ? tr('Abrir enlace externo', 'Open external link')
            : tr('Abrir nota enlazada', 'Open linked note'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              trimmed,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: JiyueTokens.fontSm,
                color: colors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isExternal
                  ? tr('En escritorio: Shift + clic abre directo en el navegador.', 'On desktop: Shift + click opens directly in browser.')
                  : tr('En escritorio: Shift + clic abre la nota directo.', 'On desktop: Shift + click opens the note directly.'),
              style: TextStyle(
                fontSize: JiyueTokens.fontXs,
                color: colors.textMuted,
              ),
            ),
          ],
        ),
        actions: [
          JiyueButton(
            colors: colors,
            label: tr('Copiar', 'Copy'),
            icon: 'copy',
            kind: JiyueButtonKind.secondary,
            size: JiyueControlSize.sm,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: trimmed));
              Navigator.of(ctx).pop(false);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(tr('Enlace copiado', 'Link copied'))),
              );
            },
          ),
          const SizedBox(width: 8),
          JiyueButton(
            colors: colors,
            label: isExternal ? tr('Abrir enlace', 'Open Link') : tr('Abrir nota', 'Open Note'),
            icon: isExternal ? 'link' : 'eye',
            kind: JiyueButtonKind.primary,
            size: JiyueControlSize.sm,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // External URLs: http, https, mailto
    if (isExternal) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null) {
        final launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (!launched && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('No se pudo abrir el enlace', 'Could not open link'))),
          );
        }
      }
      return;
    }

    // Percent-decode relative markdown links like folder/my%20note.md
    try {
      trimmed = Uri.decodeComponent(trimmed);
    } catch (_) {}

    final resolved = await widget.vaultService.resolveLink(_note!.path, trimmed);
    if (!mounted) return;

    if (resolved != null) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReaderPage(
            notePath: resolved,
            themeProvider: widget.themeProvider,
            vaultService: widget.vaultService,
          ),
        ),
      );
      _loadNote();
      return;
    }

    // Target does not exist yet: offer to create it.
    final beforePipe = trimmed.split('|').first;
    final cleanTitle =
        beforePipe.split('#').first.replaceAll(RegExp(r'\.md$', caseSensitive: false), '').trim();
    if (cleanTitle.isEmpty) return;

    final shouldCreate = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return JiyueDialog(
          colors: colors,
          icon: 'file-plus',
          title: tr('Nota no creada', 'Note not created yet'),
          content: Text(
            tr('La nota «$cleanTitle» no existe. ¿Crearla ahora?', 'Note "$cleanTitle" does not exist. Create it now?'),
            style: TextStyle(
              fontSize: JiyueTokens.fontBase,
              color: colors.textSecondary,
              height: 1.45,
            ),
          ),
          actions: [
            JiyueButton(
              colors: colors,
              label: tr('Cancelar', 'Cancel'),
              kind: JiyueButtonKind.secondary,
              size: JiyueControlSize.sm,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            const SizedBox(width: 8),
            JiyueButton(
              colors: colors,
              label: tr('Crear nota', 'Create Note'),
              icon: 'plus',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.sm,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        );
      },
    );

    if (shouldCreate == true && mounted) {
      final created = await widget.vaultService.createNote(
        cleanTitle,
        '# $cleanTitle\n\n',
      );
      if (created != null && mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EditorPage(
              notePath: created.path,
              initialContent: '# $cleanTitle\n\n',
              themeProvider: widget.themeProvider,
              vaultService: widget.vaultService,
            ),
          ),
        );
        _loadNote();
      }
    }
  }

  void _openOutlineSheet() {
    if (_note == null) return;
    final colors = widget.themeProvider.colors;
    final content = _note!.content;
    final totalLines = content.split('\n').length.clamp(1, 1000000);
    final headings = _extractHeadings(content);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return JiyueModalSheet(
          colors: colors,
          icon: 'hierarchy-2',
          title: tr('Esquema', 'Outline'),
          subtitle: tr('${headings.length} encabezados; toca para saltar', '${headings.length} headings; tap to jump'),
          child: headings.isEmpty
              ? JiyueEmptyState(
                  colors: colors,
                  icon: 'hierarchy-2',
                  title: tr('Sin encabezados en esta nota', 'No headings in this note'),
                  subtitle: tr('Usa # para añadir encabezados', 'Use # to add headings'),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: headings.map((h) {
                    return Padding(
                      padding: EdgeInsets.only(
                        left: ((h.level - 1) * 14).toDouble(),
                        bottom: 6,
                      ),
                      child: JiyueSectionCard(
                        colors: colors,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          if (_scrollController.hasClients) {
                            final max =
                                _scrollController.position.maxScrollExtent;
                            final ratio =
                                (h.lineIndex / totalLines).clamp(0.0, 1.0);
                            _scrollController.animateTo(
                              max * ratio,
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                            );
                          }
                        },
                        child: Row(
                          children: [
                            JiyueBadge(
                              colors: colors,
                              label: 'H${h.level}',
                              tone: h.level <= 2
                                  ? JiyueBadgeTone.accent
                                  : JiyueBadgeTone.neutral,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                h.text,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: JiyueTokens.fontBase,
                                  fontWeight: h.level == 1
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
        );
      },
    );
  }

  void _openLinksSheet() {
    if (_note == null) return;
    final colors = widget.themeProvider.colors;
    final backlinks = _note!.backlinks;
    final outlinks = _note!.wikilinks;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return JiyueModalSheet(
          colors: colors,
          icon: 'affiliate',
          title: tr('Enlaces', 'Links'),
          subtitle: tr('${backlinks.length} inversos · ${outlinks.length} salientes', '${backlinks.length} backlinks · ${outlinks.length} outgoing'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              JiyueSectionHeader(
                colors: colors,
                title: tr('Enlaces inversos', 'Backlinks'),
              ),
              if (backlinks.isEmpty)
                JiyueBanner(
                  colors: colors,
                  tone: JiyueBadgeTone.neutral,
                  message: tr('Sin enlaces inversos', 'No backlinks yet'),
                )
              else
                ...backlinks.map((item) {
                  return JiyueSectionCard(
                    colors: colors,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _openLinkedTarget(item.path);
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            JiyueIcon('file-text', color: colors.accent, size: 14),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: JiyueTokens.fontBase,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              item.path,
                              style: TextStyle(
                                fontSize: JiyueTokens.fontXs,
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                        if (item.snippet.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            item.snippet,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: JiyueTokens.fontXs,
                              color: colors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }),

              const SizedBox(height: 14),
              JiyueSectionHeader(
                colors: colors,
                title: tr('Enlaces salientes', 'Outgoing links'),
              ),
              if (outlinks.isEmpty)
                JiyueBanner(
                  colors: colors,
                  tone: JiyueBadgeTone.neutral,
                  message: tr('Sin enlaces [[wiki]]', 'No [[wikilinks]] in this note'),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: outlinks.map((target) {
                    return JiyueTagChip(
                      colors: colors,
                      icon: 'link',
                      accent: true,
                      label: '[[$target]]',
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _openLinkedTarget(target);
                      },
                    );
                  }).toList(),
                ),
            ],
          ),
        );
      },
    );
  }

  String _formatModifiedTime(int ms) {
    if (ms <= 0) return tr('Desconocido', 'Unknown');
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  Future<void> _openMoreActionsSheet() async {
    if (_note == null) return;
    final colors = widget.themeProvider.colors;
    final note = _note!;
    final content = note.content;
    final totalChars = content.length;
    final nonSpaceChars = content.replaceAll(RegExp(r'\s+'), '').length;
    final lineCount = content.isEmpty ? 0 : content.split('\n').length;
    final readMinutes = (nonSpaceChars / 350).ceil().clamp(1, 999);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return JiyueModalSheet(
          colors: colors,
          icon: 'dots',
          title: tr('Detalles y acciones', 'Note Details & Actions'),
          subtitle: note.path,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              JiyueSectionHeader(
                colors: colors,
                title: tr('Estadísticas y metadatos', 'Stats & Metadata'),
                padding: const EdgeInsets.only(bottom: 6),
              ),
              JiyueSectionCard(
                colors: colors,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _statRow(colors, tr('Caracteres totales / sin espacios', 'Total / non-space chars'), tr('$totalChars / $nonSpaceChars', '$totalChars / $nonSpaceChars chars')),
                    const SizedBox(height: 6),
                    _statRow(colors, tr('Líneas / lectura estimada', 'Lines / read time'), tr('$lineCount líneas · ~$readMinutes min', '$lineCount lines · ~$readMinutes min')),
                    const SizedBox(height: 6),
                    _statRow(
                      colors,
                      tr('Enlaces', 'Links'),
                      tr('${note.wikilinks.length} sal. · ${note.backlinks.length} inv.', '${note.wikilinks.length} out · ${note.backlinks.length} back'),
                    ),
                    const SizedBox(height: 6),
                    _statRow(
                      colors,
                      tr('Modificado', 'Modified'),
                      _formatModifiedTime(note.modifiedMs),
                    ),
                    const SizedBox(height: 6),
                    _statRow(colors, tr('Ruta', 'Path'), note.path),
                  ],
                ),
              ),

              const SizedBox(height: 14),
              JiyueSectionHeader(
                colors: colors,
                title: tr('Acciones', 'Actions'),
                padding: const EdgeInsets.only(bottom: 8),
              ),
              Row(
                children: [
                  Expanded(
                    child: JiyueButton(
                      colors: colors,
                      label: tr('Copiar todo', 'Copy All'),
                      icon: 'copy',
                      kind: JiyueButtonKind.secondary,
                      size: JiyueControlSize.md,
                      expand: true,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: content));
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(tr('Markdown copiado al portapapeles', 'Copied Markdown to clipboard'))),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: JiyueButton(
                      colors: colors,
                      label: tr('Compartir', 'Share'),
                      icon: 'download',
                      kind: JiyueButtonKind.secondary,
                      size: JiyueControlSize.md,
                      expand: true,
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        final sep = Platform.pathSeparator;
                        final fullPath =
                            '${widget.vaultService.vaultPath}$sep${note.path.split('/').join(sep)}';
                        final shared = await PlatformBridge.shareFile(
                          fullPath,
                          title: '${note.title}.md',
                        );
                        if (!shared && mounted) {
                          Clipboard.setData(ClipboardData(text: fullPath));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(tr('Compartir no disponible; ruta copiada', 'Share unavailable; path copied')),
                            ),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              JiyueButton(
                colors: colors,
                label: tr('Presentar diapositivas', 'Present Slides'),
                icon: 'layout-columns',
                kind: JiyueButtonKind.primary,
                size: JiyueControlSize.md,
                expand: true,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SlidesPage(
                        title: note.title,
                        content: content,
                        colors: colors,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: JiyueButton(
                      colors: colors,
                      label: tr('Kanban', 'Kanban'),
                      icon: 'table',
                      kind: JiyueButtonKind.secondary,
                      size: JiyueControlSize.md,
                      expand: true,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context)
                            .push(
                              MaterialPageRoute(
                                builder: (_) => KanbanPage(
                                  notePath: note.path,
                                  noteTitle: note.title,
                                  initialContent: content,
                                  vaultService: widget.vaultService,
                                  colors: colors,
                                ),
                              ),
                            )
                            .then((_) => _loadNote());
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: JiyueButton(
                      colors: colors,
                      label: tr('Tarjetas', 'Flashcards'),
                      icon: 'sparkles',
                      kind: JiyueButtonKind.secondary,
                      size: JiyueControlSize.md,
                      expand: true,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => FlashcardsPage(
                              vaultService: widget.vaultService,
                              colors: colors,
                              singleNotePath: note.path,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: JiyueButton(
                      colors: colors,
                      label: tr('Linter / Fix', 'Linter / Fix'),
                      icon: 'check',
                      kind: JiyueButtonKind.secondary,
                      size: JiyueControlSize.md,
                      expand: true,
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        final known = _vaultNotes.map((n) => n.title.toLowerCase()).toSet();
                        final issues = MarkdownLinter.lint(content, known);
                        await showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (sctx) => JiyueModalSheet(
                            colors: colors,
                            icon: 'check',
                            title: tr('Linter (${issues.length})', 'Linter (${issues.length})'),
                            subtitle: note.title,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (issues.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 24),
                                    child: Text(
                                      tr('Sin problemas detectados.', 'No issues detected.'),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: colors.textMuted),
                                    ),
                                  )
                                else
                                  ...issues.map(
                                    (iss) => Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        children: [
                                          JiyueIcon(
                                            'alert-triangle',
                                            color: iss.isError ? colors.danger : colors.accent,
                                            size: 14,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'L${iss.line}',
                                            style: TextStyle(
                                              color: colors.textMuted,
                                              fontSize: JiyueTokens.fontXs,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              iss.message,
                                              style: TextStyle(
                                                color: colors.textPrimary,
                                                fontSize: JiyueTokens.fontSm,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                if (issues.any((e) => e.fixable)) ...[
                                  const SizedBox(height: 12),
                                  JiyueButton(
                                    colors: colors,
                                    label: tr('Autocorregir', 'Auto-fix'),
                                    icon: 'sparkles',
                                    kind: JiyueButtonKind.primary,
                                    size: JiyueControlSize.md,
                                    expand: true,
                                    onPressed: () async {
                                      final fixed = MarkdownLinter.autoFix(content);
                                      await widget.vaultService.saveNote(note.path, fixed);
                                      if (sctx.mounted) Navigator.of(sctx).pop();
                                      _loadNote();
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: JiyueButton(
                      colors: colors,
                      label: tr('Compositor', 'Composer'),
                      icon: 'file-plus',
                      kind: JiyueButtonKind.secondary,
                      size: JiyueControlSize.md,
                      expand: true,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        NoteComposerSheet.show(
                          context,
                          notePath: note.path,
                          content: content,
                          vaultService: widget.vaultService,
                          colors: colors,
                        ).then((changed) {
                          if (changed) _loadNote();
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: JiyueButton(
                      colors: colors,
                      label: tr('Renombrar', 'Rename'),
                      icon: 'pencil',
                      kind: JiyueButtonKind.secondary,
                      size: JiyueControlSize.md,
                      expand: true,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _renameCurrentNote();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: JiyueButton(
                      colors: colors,
                      label: tr('Papelera', 'Trash'),
                      icon: 'trash',
                      kind: JiyueButtonKind.danger,
                      size: JiyueControlSize.md,
                      expand: true,
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        final moved = await TrashService.moveToTrash(
                          widget.vaultService.vaultPath,
                          note.path,
                        );
                        if (!mounted) return;
                        if (moved) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(tr('Movida a la papelera', 'Moved to Trash'))),
                          );
                          Navigator.of(context).pop();
                        } else {
                          _confirmDeleteCurrentNote();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _statRow(JiyueThemeColors colors, String label, String value) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: JiyueTokens.fontXs,
            color: colors.textMuted,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: JiyueTokens.fontSm,
              fontWeight: FontWeight.w500,
              color: colors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _renameCurrentNote() async {
    if (_note == null) return;
    final colors = widget.themeProvider.colors;
    final ctrl = TextEditingController(text: _note!.title);

    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return JiyueDialog(
          colors: colors,
          icon: 'pencil',
          title: tr('Renombrar nota', 'Rename Note'),
          content: JiyueTextField(
            colors: colors,
            controller: ctrl,
            autofocus: true,
            label: tr('Nuevo título', 'New title'),
            hintText: tr('Escribe el nuevo título...', 'Enter new title...'),
            onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
          ),
          actions: [
            JiyueButton(
              colors: colors,
              label: tr('Cancelar', 'Cancel'),
              kind: JiyueButtonKind.secondary,
              size: JiyueControlSize.sm,
              onPressed: () => Navigator.of(ctx).pop(null),
            ),
            const SizedBox(width: 8),
            JiyueButton(
              colors: colors,
              label: tr('Guardar', 'Save'),
              icon: 'check',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.sm,
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            ),
          ],
        );
      },
    );

    if (newTitle == null || newTitle.isEmpty || newTitle == _note!.title) {
      return;
    }

    final renamedPath = await widget.vaultService.renameNote(
      _note!.path,
      newTitle,
    );
    if (!mounted) return;
    if (renamedPath != null) {
      _currentPath = renamedPath;
      await _loadNote();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Renombrada a «$newTitle»', 'Renamed to "$newTitle"'))),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Error al renombrar; revisa el nombre', 'Rename failed; check title'))),
      );
    }
  }

  Future<void> _confirmDeleteCurrentNote() async {
    if (_note == null) return;
    final colors = widget.themeProvider.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return JiyueDialog(
          colors: colors,
          icon: 'trash',
          title: tr('Eliminar', 'Delete'),
          content: Text(
            tr('¿Eliminar «${_note!.title}» permanentemente?', 'Permanently delete "${_note!.title}"?'),
            style: TextStyle(
              fontSize: JiyueTokens.fontBase,
              color: colors.textSecondary,
              height: 1.45,
            ),
          ),
          actions: [
            JiyueButton(
              colors: colors,
              label: tr('Cancelar', 'Cancel'),
              kind: JiyueButtonKind.secondary,
              size: JiyueControlSize.sm,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            const SizedBox(width: 8),
            JiyueButton(
              colors: colors,
              label: tr('Eliminar', 'Delete'),
              icon: 'trash',
              kind: JiyueButtonKind.danger,
              size: JiyueControlSize.sm,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      final ok = await widget.vaultService.deleteNote(_note!.path);
      if (mounted) {
        if (ok) {
          Navigator.of(context).pop(true);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('Error al eliminar; revisa permisos', 'Delete failed; check permissions'))),
          );
        }
      }
    }
  }

  void _openAiPolish() {
    if (_note == null || _note!.content.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('La nota está vacía', 'Note is empty'))),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AiPolishSheet(
        initialText: _note!.content,
        vaultService: widget.vaultService,
        themeProvider: widget.themeProvider,
        onApply: (polished, isReplace) async {
          final newContent =
              isReplace ? polished : '${_note!.content}\n\n$polished';
          final ok = await widget.vaultService.saveNote(_note!.path, newContent);
          if (mounted) {
            if (ok) {
              _loadNote();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(isReplace ? tr('Nota actualizada', 'Note updated') : tr('Insertado al final', 'Appended to note')),
                ),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(tr('Error al guardar', 'Failed to save'))),
              );
            }
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.themeProvider.colors;

    if (_loading) {
      return Scaffold(
        backgroundColor: colors.surface,
        body: Center(
          child: CircularProgressIndicator(color: colors.accent),
        ),
      );
    }

    if (_note == null) {
      return Scaffold(
        backgroundColor: colors.surface,
        appBar: AppBar(
          backgroundColor: colors.panel,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: Center(
            child: JiyueIconButton(
              colors: colors,
              icon: 'chevron-left',
              size: 34,
              iconSize: 18,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: JiyueDivider(colors: colors),
          ),
        ),
        body: JiyueEmptyState(
          colors: colors,
          icon: 'file-text',
          title: tr('Nota no encontrada', 'Note not found'),
          subtitle: tr('Puede haberse movido o eliminado ($_currentPath)', 'It may have been moved or deleted ($_currentPath)'),
        ),
      );
    }

    final totalLinks = _note!.wikilinks.length + _note!.backlinks.length;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        backgroundColor: colors.panel,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: JiyueDivider(colors: colors),
        ),
        leading: Center(
          child: JiyueIconButton(
            colors: colors,
            icon: 'chevron-left',
            size: 34,
            iconSize: 18,
            tooltip: tr('Volver', 'Back'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        title: JiyueSegmented(
          colors: colors,
          items: [
            (tr('Leer', 'Read'), 'eye'),
            (tr('Editar', 'Edit'), 'pencil'),
          ],
          selectedIndex: 0,
          onChanged: (idx) {
            if (idx == 1) _openEditor();
          },
        ),
        actions: [
          JiyueIconButton(
            colors: colors,
            icon: 'sparkles',
            size: 32,
            iconSize: 17,
            tooltip: tr('Pulido / resumen con IA', 'AI Polish / Summary'),
            onPressed: _openAiPolish,
          ),
          JiyueIconButton(
            colors: colors,
            icon: 'palette',
            size: 32,
            iconSize: 17,
            tooltip: tr('Cambiar tema', 'Toggle theme'),
            onPressed: () {
              final next = widget.themeProvider.themeId == JiyueThemeId.ink
                  ? JiyueThemeId.fog
                  : JiyueThemeId.ink;
              widget.themeProvider.setTheme(next);
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: JiyueIconButton(
              colors: colors,
              icon: 'dots',
              size: 32,
              iconSize: 17,
              tooltip: tr('Más opciones', 'More options'),
              onPressed: _openMoreActionsSheet,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 真实库名与子目录面包屑
            Row(
              children: [
                JiyueIcon('folder', color: colors.textMuted, size: 13),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _breadcrumbText(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: JiyueTokens.fontXs,
                      color: colors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 大标题
            Text(
              _note!.title,
              style: TextStyle(
                fontSize: JiyueTokens.fontXl,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),

            // 元信息
            Row(
              children: [
                JiyueIcon('clock', color: colors.textMuted, size: 12),
                const SizedBox(width: 6),
                Text(
                  tr('${_note!.content.length} car. · ${_note!.wikilinks.length} sal. · ${_note!.backlinks.length} inv.', '${_note!.content.length} chars · ${_note!.wikilinks.length} out · ${_note!.backlinks.length} back'),
                  style: TextStyle(
                    fontSize: JiyueTokens.fontXs,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // WikiLinks 双链胶囊流（智能解析跳转）
            if (_note!.wikilinks.isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _note!.wikilinks.map((link) {
                  return JiyueTagChip(
                    colors: colors,
                    icon: 'link',
                    accent: true,
                    label: '[[$link]]',
                    onTap: () => _openLinkedTarget(link),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
            ],

            JiyueDivider(colors: colors),
            const SizedBox(height: 14),

            // Markdown 正文渲染（支持库内路径、图片、SVG、灯箱、表格网格与 Dataview）
            MarkdownBody(
              data: MarkdownPreprocessor.process(
                _note!.content,
                vaultPath: widget.vaultService.vaultPath,
                notes: _vaultNotes,
                currentNotePath: _note!.path,
              ),
              selectable: true,
              onTapLink: (_, href, _) {
                if (href != null && href.isNotEmpty) {
                  _openLinkedTarget(href);
                }
              },
              imageBuilder: (uri, title, alt) {
                return _buildMarkdownImage(colors, uri, alt);
              },
              styleSheet: MarkdownStyleSheet(
                p: TextStyle(
                  fontSize: JiyueTokens.fontMd,
                  height: 1.65,
                  color: colors.textPrimary,
                ),
                h1: TextStyle(
                  fontSize: JiyueTokens.fontXl,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
                h2: TextStyle(
                  fontSize: JiyueTokens.fontLg,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
                h3: TextStyle(
                  fontSize: JiyueTokens.fontMd,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
                code: TextStyle(
                  fontSize: JiyueTokens.fontSm,
                  fontFamily: 'monospace',
                  backgroundColor: colors.elevated,
                  color: colors.accent,
                ),
                codeblockDecoration: BoxDecoration(
                  color: colors.elevated,
                  borderRadius: BorderRadius.circular(JiyueTokens.radiusMd),
                  border: Border.all(color: colors.borderSubtle, width: 1),
                ),
                blockquoteDecoration: BoxDecoration(
                  color: colors.panel,
                  borderRadius: BorderRadius.circular(JiyueTokens.radiusSm),
                  border: Border(
                    left: BorderSide(color: colors.accent, width: 3),
                  ),
                ),
                tableBorder: TableBorder.all(
                  color: colors.border,
                  width: 1,
                ),
                tableHead: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
                tableHeadAlign: TextAlign.left,
                tableCellsPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                tableCellsDecoration: BoxDecoration(
                  color: colors.panel.withAlpha(110),
                ),
                listBullet: TextStyle(color: colors.accent),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: colors.panel,
          border: Border(
            top: BorderSide(color: colors.borderSubtle, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                _readingAction(
                  colors: colors,
                  icon: 'hierarchy-2',
                  label: tr('Esquema', 'Outline'),
                  color: colors.textSecondary,
                  onTap: _openOutlineSheet,
                ),
                _readingAction(
                  colors: colors,
                  icon: _isBookmarked ? 'bookmark-filled' : 'bookmark',
                  label: _isBookmarked ? tr('Marcada', 'Bookmarked') : tr('Marcar', 'Bookmark'),
                  color: _isBookmarked ? colors.accent : colors.textSecondary,
                  onTap: _toggleBookmark,
                ),
                _readingAction(
                  colors: colors,
                  icon: 'affiliate',
                  label: totalLinks > 0 ? tr('Enlaces ($totalLinks)', 'Links ($totalLinks)') : tr('Enlace', 'Link'),
                  color: colors.textSecondary,
                  onTap: _openLinksSheet,
                ),
                _readingAction(
                  colors: colors,
                  icon: 'pencil',
                  label: tr('Editar', 'Edit'),
                  color: colors.accent,
                  onTap: _openEditor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _scrollToHeading(String headingText) {
    if (_note == null || !_scrollController.hasClients) return;
    final headings = _extractHeadings(_note!.content);
    final totalLines = _note!.content.split('\n').length.clamp(1, 1000000);
    final target = headingText.trim().toLowerCase();
    for (final h in headings) {
      if (h.text.trim().toLowerCase() == target) {
        final frac = (h.lineIndex / totalLines).clamp(0.0, 1.0);
        final offset = _scrollController.position.maxScrollExtent * frac;
        _scrollController.animateTo(
          offset,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
        return;
      }
    }
  }

  Widget _buildMarkdownImage(JiyueThemeColors colors, Uri uri, String? alt) {
    final raw = uri.toString();
    final widthHint = MarkdownPreprocessor.extractWidthHint(uri);
    final cleanSrc = MarkdownPreprocessor.stripWidthHint(raw);
    final isRemote = MarkdownPreprocessor.isRemoteImage(cleanSrc);
    final isSvg = MarkdownPreprocessor.isSvg(cleanSrc);

    Widget content;
    VoidCallback? onTapLightbox;

    if (isRemote) {
      if (isSvg) {
        content = SvgPicture.network(
          cleanSrc,
          width: widthHint,
          placeholderBuilder: (_) => _imagePlaceholder(colors, alt, loading: true),
        );
        onTapLightbox = () => _openLightbox(
              colors: colors,
              child: SvgPicture.network(cleanSrc),
              caption: alt,
              imageSrc: cleanSrc,
            );
      } else {
        content = Image.network(
          cleanSrc,
          width: widthHint,
          fit: BoxFit.contain,
          loadingBuilder: (ctx, child, progress) {
            if (progress == null) return child;
            return _imagePlaceholder(colors, alt, loading: true);
          },
          errorBuilder: (_, __, ___) => _imagePlaceholder(
            colors,
            alt ?? cleanSrc,
            error: true,
          ),
        );
        onTapLightbox = () => _openLightbox(
              colors: colors,
              child: Image.network(cleanSrc, fit: BoxFit.contain),
              caption: alt,
              imageSrc: cleanSrc,
            );
      }
    } else {
      final file = MarkdownPreprocessor.resolveLocalImage(
        rawPath: raw,
        vaultPath: widget.vaultService.vaultPath,
        currentNotePath: _note?.path,
      );
      if (file == null) {
        return _imagePlaceholder(colors, alt ?? cleanSrc, error: true);
      }
      if (isSvg) {
        content = SvgPicture.file(
          file,
          width: widthHint,
          placeholderBuilder: (_) => _imagePlaceholder(colors, alt, loading: true),
        );
        onTapLightbox = () => _openLightbox(
              colors: colors,
              child: SvgPicture.file(file),
              caption: alt,
              imageSrc: cleanSrc,
            );
      } else {
        content = Image.file(
          file,
          width: widthHint,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => _imagePlaceholder(
            colors,
            alt ?? cleanSrc,
            error: true,
          ),
        );
        onTapLightbox = () => _openLightbox(
              colors: colors,
              child: Image.file(file, fit: BoxFit.contain),
              caption: alt,
              imageSrc: cleanSrc,
            );
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: GestureDetector(
        onTap: onTapLightbox,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(JiyueTokens.radiusMd),
          child: content,
        ),
      ),
    );
  }

  Widget _imagePlaceholder(
    JiyueThemeColors colors,
    String? label, {
    bool loading = false,
    bool error = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      decoration: BoxDecoration(
        color: colors.elevated,
        borderRadius: BorderRadius.circular(JiyueTokens.radiusMd),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: colors.accent),
            )
          else
            JiyueIcon(
              'photo',
              color: error ? colors.danger : colors.textMuted,
              size: 16,
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              loading
                  ? tr('Cargando imagen...', 'Loading image...')
                  : (label != null && label.isNotEmpty
                      ? tr('Imagen no encontrada: $label', 'Image not found: $label')
                      : tr('Imagen no encontrada', 'Image not found')),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: JiyueTokens.fontXs,
                color: colors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String? _findImageLineFor(String content, String rawSrc) {
    final decoded = (() {
      try {
        return Uri.decodeComponent(rawSrc);
      } catch (_) {
        return rawSrc;
      }
    })();
    final base = decoded.split('/').last;
    for (final line in content.split('\n')) {
      final hasEmbed = line.contains('![[') || line.contains('![') || line.toLowerCase().contains('<img');
      if (!hasEmbed) continue;
      if (line.contains(rawSrc) || line.contains(decoded) || (base.isNotEmpty && line.contains(base))) {
        return line;
      }
    }
    return null;
  }

  String _rewriteImageWidthLine(String line, int? width) {
    final t = line.trim();
    if (t.startsWith('![[')) {
      final end = t.indexOf(']]');
      if (end > 3) {
        final parts = t.substring(3, end).split('|').map((s) => s.trim()).toList();
        final target = parts.removeAt(0);
        if (parts.isNotEmpty && RegExp(r'^\d+(?:x\d+)?$').hasMatch(parts.last)) {
          parts.removeLast();
        }
        if (width != null) parts.add('$width');
        final suffix = t.substring(end + 2);
        return parts.isEmpty ? '![[$target]]$suffix' : '![[$target|${parts.join('|')}]]$suffix';
      }
    }
    if (t.startsWith('![')) {
      final mid = t.indexOf('](');
      if (mid > 2) {
        var alt = t.substring(2, mid);
        final rest = t.substring(mid);
        alt = alt.replaceFirst(RegExp(r'\|\d+(?:x\d+)?$'), '');
        return width != null ? '![$alt|$width$rest' : '![$alt$rest';
      }
    }
    return line;
  }

  Future<void> _replaceImageLine(String oldLine, String? newLine) async {
    if (_note == null) return;
    final content = _note!.content;
    final updated = newLine == null
        ? content.replaceFirst('$oldLine\n', '').replaceFirst(oldLine, '')
        : content.replaceFirst(oldLine, newLine);
    await widget.vaultService.saveNote(_note!.path, updated);
    await _loadNote();
  }

  void _openLightbox({
    required JiyueThemeColors colors,
    required Widget child,
    String? caption,
    String? imageSrc,
  }) {
    final noteContent = _note?.content ?? '';
    final matchedLine = imageSrc != null ? _findImageLineFor(noteContent, imageSrc) : null;

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withAlpha(235),
      builder: (ctx) {
        Widget sizeChip(String label, int? width) => InkWell(
              onTap: matchedLine == null
                  ? null
                  : () async {
                      final updated = _rewriteImageWidthLine(matchedLine, width);
                      await _replaceImageLine(matchedLine, updated);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            );

        return Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 5.0,
                  child: child,
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: SafeArea(
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 28),
                    tooltip: tr('Cerrar', 'Close'),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 16,
                child: SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (caption != null && caption.trim().isNotEmpty) ...[
                        Text(
                          caption.trim(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (matchedLine != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xCC181825),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              sizeChip('Auto', null),
                              sizeChip('250', 250),
                              sizeChip('450', 450),
                              sizeChip('650', 650),
                              InkWell(
                                onTap: () async {
                                  final ctrl = TextEditingController(text: matchedLine);
                                  String? edited;
                                  try {
                                    edited = await showDialog<String>(
                                      context: ctx,
                                      builder: (dctx) => JiyueDialog(
                                        colors: colors,
                                        icon: 'code',
                                        title: tr('Editar código de imagen', 'Edit Image Code'),
                                        content: JiyueTextField(
                                          colors: colors,
                                          controller: ctrl,
                                          autofocus: true,
                                          maxLines: 3,
                                        ),
                                        actions: [
                                          JiyueButton(
                                            colors: colors,
                                            label: tr('Cancelar', 'Cancel'),
                                            kind: JiyueButtonKind.secondary,
                                            size: JiyueControlSize.sm,
                                            onPressed: () => Navigator.of(dctx).pop(null),
                                          ),
                                          const SizedBox(width: 8),
                                          JiyueButton(
                                            colors: colors,
                                            label: tr('Aplicar', 'Apply'),
                                            icon: 'check',
                                            kind: JiyueButtonKind.primary,
                                            size: JiyueControlSize.sm,
                                            onPressed: () => Navigator.of(dctx).pop(ctrl.text),
                                          ),
                                        ],
                                      ),
                                    );
                                  } finally {
                                    ctrl.dispose();
                                  }
                                  if (edited != null && edited != matchedLine) {
                                    await _replaceImageLine(matchedLine, edited);
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                  }
                                },
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: colors.accent.withAlpha(70),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    tr('Código ▾', 'Code ▾'),
                                    style: const TextStyle(color: Colors.white, fontSize: 12),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () {
                                  Clipboard.setData(ClipboardData(text: matchedLine));
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(content: Text(tr('Código copiado', 'Code copied'))),
                                  );
                                },
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: Colors.white12,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(tr('Copiar', 'Copy'), style: const TextStyle(color: Colors.white, fontSize: 12)),
                                ),
                              ),
                              InkWell(
                                onTap: () async {
                                  await _replaceImageLine(matchedLine, null);
                                  if (ctx.mounted) Navigator.of(ctx).pop();
                                },
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: colors.danger.withAlpha(110),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(tr('Eliminar', 'Delete'), style: const TextStyle(color: Colors.white, fontSize: 12)),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _readingAction({
    required JiyueThemeColors colors,
    required String icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(JiyueTokens.radiusMd),
          splashColor: colors.active,
          highlightColor: colors.hover,
          child: SizedBox(
            height: double.infinity,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                JiyueIcon(icon, color: color, size: 15),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: JiyueTokens.fontSm,
                      fontWeight: FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
