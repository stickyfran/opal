import 'dart:io';
import '../models/note.dart';
import 'i18n.dart';

/// Preprocesses Obsidian- and Noteriv-flavored Markdown into clean Markdown
/// compatible with `flutter_markdown`, including:
/// - YAML frontmatter stripping for reading mode
/// - Obsidian comments (`%%...%%`) removal
/// - Inline footnotes (`^[text]`) rendered as superscript references + bottom notes
/// - Wikilinks (`[[Note]]`, `[[Note|Alias]]`, `[[Note#Heading]]`) -> `wikilink://...`
/// - Image embeds (`![[img.png|300]]`, `![[img.png|300x200]]`, `![alt|300](path)`,
///   and standalone HTML `<img>` tags) with `#w=300` sizing hints
/// - Bare `www.` autolinks -> `[www...](https://www...)`
/// - Obsidian callouts (`> [!note] Title`, `> [!tip]`, `> [!warning]`, etc.)
/// - Standalone `[TOC]` expansion into clickable heading links
/// - Fenced ` ```dataview ` blocks (`LIST`, `TABLE`, `TASK`, `FROM`, `WHERE`, `SORT`, `LIMIT`)
class MarkdownPreprocessor {
  static final RegExp _frontmatterRe = RegExp(
    r'^---\r?\n[\s\S]*?\r?\n---(?:\r?\n|$)',
  );
  static final RegExp _blockCommentRe = RegExp(
    r'%%[\s\S]*?%%',
    multiLine: true,
  );
  static final RegExp _inlineFootnoteRe = RegExp(r'\^\[([^\]]+)\]');
  static final RegExp _wikiEmbedRe = RegExp(r'!\[\[([^\]]+)\]\]');
  static final RegExp _wikiLinkRe = RegExp(r'\[\[([^\]]+)\]\]');
  static final RegExp _mdImageWidthRe = RegExp(
    r'!\[([^\]|]*)\|(\d+)(?:x\d+)?\]\(([^)]+)\)',
  );
  static final RegExp _htmlImgRe = RegExp(
    r'<img\b([^>]*)/?>',
    caseSensitive: false,
  );
  static final RegExp _htmlAttrSrcRe = RegExp(
    r'''src\s*=\s*(?:"([^"]+)"|'([^']+)'|([^\s>]+))''',
    caseSensitive: false,
  );
  static final RegExp _htmlAttrAltRe = RegExp(
    r'''alt\s*=\s*(?:"([^"]*)"|'([^']*)')''',
    caseSensitive: false,
  );
  static final RegExp _htmlAttrWidthRe = RegExp(
    r'''width\s*=\s*(?:"(\d+)"|'(\d+)'|(\d+))''',
    caseSensitive: false,
  );
  static final RegExp _calloutRe = RegExp(
    r'^(\s*>\s*)\[!([A-Za-z-]+)\]([+-]?)(?:\s+(.*))?$',
  );
  static final RegExp _wwwAutolinkRe = RegExp(
    r'(^|[\s(>])(www\.[A-Za-z0-9.-]+\.[A-Za-z]{2,}[^\s<)]*)',
    multiLine: true,
  );
  static final RegExp _headingRe = RegExp(r'^(#{1,6})\s+(.+?)\s*#*\s*$');
  static final RegExp _taskRe = RegExp(r'^\s*[-*]\s+\[([ xX])\]\s+(.+)$');

  static const Set<String> _imageExts = {
    'png',
    'jpg',
    'jpeg',
    'gif',
    'webp',
    'bmp',
    'svg',
    'avif',
    'heic',
  };

  /// Returns preprocessed Markdown for reading mode.
  /// [vaultPath] and [notes] are optional and enable live `dataview` queries.
  static String process(
    String raw, {
    String? vaultPath,
    List<NoteSummary> notes = const [],
    String? currentNotePath,
  }) {
    var text = raw.replaceAll('\r\n', '\n');

    // 1. Strip YAML frontmatter for reading mode.
    text = text.replaceFirst(_frontmatterRe, '');

    // 2. Strip Obsidian comments outside fenced code blocks.
    text = _mapOutsideCodeFences(text, (segment) {
      return segment.replaceAll(_blockCommentRe, '');
    });

    // 3. Evaluate fenced ```dataview blocks before transforming links.
    text = _evaluateDataviewBlocks(
      text,
      vaultPath: vaultPath,
      notes: notes,
    );

    // 4. Convert HTML <img>, image embeds, wikilinks, callouts, www links, footnotes.
    final collectedFootnotes = <String>[];
    final headings = _extractHeadingsForToc(text);

    final lines = text.split('\n');
    final out = <String>[];
    var inFence = false;

    for (final line in lines) {
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('```') || trimmed.startsWith('~~~')) {
        inFence = !inFence;
        out.add(line);
        continue;
      }
      if (inFence) {
        out.add(line);
        continue;
      }

      // [TOC] directive
      if (trimmed.trim().toUpperCase() == '[TOC]') {
        out.add(_renderToc(headings));
        continue;
      }

      var processed = line;

      // Obsidian callout header: > [!note] Optional title
      final calloutMatch = _calloutRe.firstMatch(processed);
      if (calloutMatch != null) {
        final prefix = calloutMatch.group(1) ?? '> ';
        final kind = (calloutMatch.group(2) ?? 'note').toLowerCase();
        final customTitle = calloutMatch.group(4)?.trim() ?? '';
        final label = customTitle.isNotEmpty ? customTitle : _calloutLabel(kind);
        final icon = _calloutIcon(kind);
        out.add('$prefix**$icon $label**');
        continue;
      }

      // HTML <img src="..." alt="..." width="300">
      processed = processed.replaceAllMapped(_htmlImgRe, (m) {
        final attrs = m.group(1) ?? '';
        final srcMatch = _htmlAttrSrcRe.firstMatch(attrs);
        final src = (srcMatch?.group(1) ??
                srcMatch?.group(2) ??
                srcMatch?.group(3) ??
                '')
            .trim();
        if (src.isEmpty) return m.group(0) ?? '';
        final altMatch = _htmlAttrAltRe.firstMatch(attrs);
        final alt = altMatch?.group(1) ?? altMatch?.group(2) ?? '';
        final widthMatch = _htmlAttrWidthRe.firstMatch(attrs);
        final width = widthMatch?.group(1) ??
            widthMatch?.group(2) ??
            widthMatch?.group(3);
        final encoded = _appendWidthHint(src, width);
        return '![$alt]($encoded)';
      });

      // Obsidian image embeds: ![[path.png|300]] or ![[Note]]
      processed = processed.replaceAllMapped(_wikiEmbedRe, (m) {
        final inner = (m.group(1) ?? '').trim();
        if (inner.isEmpty) return '';
        final parts = inner.split('|');
        final target = parts.first.trim();
        final extra = parts.length > 1 ? parts.sublist(1).join('|').trim() : '';

        if (_isImagePath(target)) {
          String? width;
          final dimMatch = RegExp(r'^(\d+)(?:x\d+)?$').firstMatch(extra);
          if (dimMatch != null) {
            width = dimMatch.group(1);
          }
          final alt = dimMatch != null ? '' : extra;
          final encoded = _appendWidthHint(target, width);
          return '![$alt]($encoded)';
        }

        // Non-image embed rendered as a link pill.
        final label = extra.isNotEmpty ? extra : target;
        final encodedTarget = Uri.encodeComponent(target);
        return '[↗ $label](wikilink://$encodedTarget)';
      });

      // Markdown image with Obsidian width syntax: ![alt|300](path)
      processed = processed.replaceAllMapped(_mdImageWidthRe, (m) {
        final alt = (m.group(1) ?? '').trim();
        final width = m.group(2);
        final src = (m.group(3) ?? '').trim();
        return '![$alt](${_appendWidthHint(src, width)})';
      });

      // Standard wikilinks: [[Target|Alias]] or [[Target#Heading]]
      processed = processed.replaceAllMapped(_wikiLinkRe, (m) {
        final inner = (m.group(1) ?? '').trim();
        if (inner.isEmpty) return '';
        final pipe = inner.indexOf('|');
        final target = (pipe >= 0 ? inner.substring(0, pipe) : inner).trim();
        final alias = pipe >= 0 ? inner.substring(pipe + 1).trim() : '';
        final display = alias.isNotEmpty ? alias : target;
        final encoded = Uri.encodeComponent(target);
        return '[$display](wikilink://$encoded)';
      });

      // Inline footnotes: ^[text]
      processed = processed.replaceAllMapped(_inlineFootnoteRe, (m) {
        final noteText = (m.group(1) ?? '').trim();
        if (noteText.isEmpty) return '';
        collectedFootnotes.add(noteText);
        final idx = collectedFootnotes.length;
        return ' `[$idx]`';
      });

      // Superscript ^text^ and subscript ~text~
      processed = processed.replaceAllMapped(
        RegExp(r'\^([^\s^][^^]*)\^'),
        (m) => '<sup>${m.group(1)}</sup>',
      );
      processed = processed.replaceAllMapped(
        RegExp(r'(?<!~)~([^\s~][^~]*)~(?!~)'),
        (m) => '<sub>${m.group(1)}</sub>',
      );

      // Definition list item (`: Definition`)
      if (trimmed.startsWith(': ')) {
        processed = '> *${trimmed.substring(2).trim()}*';
      }

      // Bare www. autolinks outside Markdown links
      processed = _linkifyWww(processed);

      out.add(processed);
    }

    if (collectedFootnotes.isNotEmpty) {
      out.add('');
      out.add('---');
      out.add('**${tr('Notas al pie', 'Footnotes')}**');
      for (var i = 0; i < collectedFootnotes.length; i++) {
        out.add('${i + 1}. ${collectedFootnotes[i]}');
      }
    }

    return out.join('\n');
  }

  /// Resolves a local image path against the vault root and active note folder.
  /// Supports `%20` percent decoding, `<...>` angle brackets, `../` inside vault,
  /// direct filesystem lookup including hidden folders, and case-insensitive
  /// basename fallback.
  static File? resolveLocalImage({
    required String rawPath,
    required String vaultPath,
    String? currentNotePath,
  }) {
    if (vaultPath.trim().isEmpty) return null;
    var clean = rawPath.trim();
    if (clean.startsWith('<') && clean.endsWith('>') && clean.length > 2) {
      clean = clean.substring(1, clean.length - 1).trim();
    }
    // Strip our optional #w=NNN hint
    final hashIdx = clean.indexOf('#w=');
    if (hashIdx >= 0) {
      clean = clean.substring(0, hashIdx);
    }
    if (clean.startsWith('file://')) {
      final f = File(Uri.parse(clean).toFilePath());
      return f.existsSync() ? f : null;
    }
    try {
      clean = Uri.decodeComponent(clean);
    } catch (_) {}

    clean = clean.replaceAll('\\', '/');
    while (clean.startsWith('./')) {
      clean = clean.substring(2);
    }

    final sep = Platform.pathSeparator;
    final vaultNorm = _normalizeDir(vaultPath);
    final candidates = <String>[];

    // 1. Relative to current note directory
    if (currentNotePath != null && currentNotePath.isNotEmpty) {
      final normNote = currentNotePath.replaceAll('\\', '/');
      final slash = normNote.lastIndexOf('/');
      if (slash > 0) {
        final noteDir = normNote.substring(0, slash);
        candidates.add('$vaultNorm$sep${noteDir.split('/').join(sep)}$sep${clean.split('/').join(sep)}');
      }
    }

    // 2. Relative to vault root
    candidates.add('$vaultNorm$sep${clean.split('/').join(sep)}');

    // 3. Common attachment folders
    for (final folder in ['Attachments', 'attachments', 'assets', 'Assets', 'images', 'Images']) {
      candidates.add('$vaultNorm$sep$folder$sep${clean.split('/').join(sep)}');
    }

    for (final c in candidates) {
      final file = File(c);
      if (file.existsSync() && _isInsideVault(file.path, vaultNorm)) {
        return file;
      }
    }

    // 4. Direct recursive case-insensitive basename fallback (including hidden dirs)
    final targetName = clean.split('/').last.toLowerCase();
    if (targetName.isEmpty) return null;
    try {
      final rootDir = Directory(vaultNorm);
      if (!rootDir.existsSync()) return null;
      for (final entity in rootDir.listSync(recursive: true, followLinks: false)) {
        if (entity is File) {
          final name = entity.path.split(sep).last.toLowerCase();
          if (name == targetName) {
            return entity;
          }
        }
      }
    } catch (_) {}

    return null;
  }

  /// Extracts an optional `#w=NNN` width hint attached by [process].
  static double? extractWidthHint(Uri uri) {
    final frag = uri.fragment;
    if (frag.startsWith('w=')) {
      return double.tryParse(frag.substring(2));
    }
    return null;
  }

  /// Strips `#w=NNN` fragment from a URI string for clean fetching/resolution.
  static String stripWidthHint(String raw) {
    final idx = raw.indexOf('#w=');
    return idx >= 0 ? raw.substring(0, idx) : raw;
  }

  static bool isRemoteImage(String raw) {
    final lower = raw.trim().toLowerCase();
    return lower.startsWith('http://') || lower.startsWith('https://');
  }

  static bool isSvg(String raw) {
    final clean = stripWidthHint(raw).split('?').first.toLowerCase();
    return clean.endsWith('.svg');
  }

  static bool _isImagePath(String raw) {
    final clean = raw.split('?').first.split('#').first.toLowerCase();
    final dot = clean.lastIndexOf('.');
    if (dot < 0 || dot == clean.length - 1) return false;
    return _imageExts.contains(clean.substring(dot + 1));
  }

  static String _appendWidthHint(String src, String? width) {
    final clean = src.trim().replaceAll(' ', '%20');
    if (width != null && width.isNotEmpty) {
      return '$clean#w=$width';
    }
    return clean;
  }

  static String _normalizeDir(String path) {
    final sep = Platform.pathSeparator;
    var p = path.trim();
    while (p.length > 1 && p.endsWith(sep)) {
      p = p.substring(0, p.length - 1);
    }
    return p;
  }

  static bool _isInsideVault(String candidatePath, String vaultPath) {
    try {
      final cand = File(candidatePath).resolveSymbolicLinksSync();
      final root = Directory(vaultPath).resolveSymbolicLinksSync();
      return cand == root || cand.startsWith('$root${Platform.pathSeparator}');
    } catch (_) {
      return true;
    }
  }

  static String _mapOutsideCodeFences(
    String input,
    String Function(String segment) transform,
  ) {
    final lines = input.split('\n');
    final buf = StringBuffer();
    final chunk = StringBuffer();
    var inFence = false;

    void flushChunk() {
      if (chunk.isNotEmpty) {
        buf.write(transform(chunk.toString()));
        chunk.clear();
      }
    }

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('```') || trimmed.startsWith('~~~')) {
        if (!inFence) {
          flushChunk();
          inFence = true;
          buf.write(line);
          if (i < lines.length - 1) buf.write('\n');
        } else {
          inFence = false;
          buf.write(line);
          if (i < lines.length - 1) buf.write('\n');
        }
        continue;
      }
      if (inFence) {
        buf.write(line);
        if (i < lines.length - 1) buf.write('\n');
      } else {
        chunk.write(line);
        if (i < lines.length - 1) chunk.write('\n');
      }
    }
    flushChunk();
    return buf.toString();
  }

  static String _linkifyWww(String line) {
    // Skip lines that already contain markdown link syntax near www.
    return line.replaceAllMapped(_wwwAutolinkRe, (m) {
      final lead = m.group(1) ?? '';
      final url = m.group(2) ?? '';
      if (lead == '(') {
        return m.group(0) ?? '';
      }
      return '$lead[$url](https://$url)';
    });
  }

  static List<(int, String)> _extractHeadingsForToc(String text) {
    final list = <(int, String)>[];
    var inFence = false;
    for (final line in text.split('\n')) {
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('```') || trimmed.startsWith('~~~')) {
        inFence = !inFence;
        continue;
      }
      if (inFence) continue;
      final m = _headingRe.firstMatch(trimmed);
      if (m != null) {
        list.add((m.group(1)!.length, m.group(2)!.trim()));
      }
    }
    return list;
  }

  static String _renderToc(List<(int, String)> headings) {
    if (headings.isEmpty) {
      return '*${tr('Sin encabezados en esta nota', 'No headings in this note')}*';
    }
    final minLevel = headings.map((h) => h.$1).reduce((a, b) => a < b ? a : b);
    final lines = <String>['**${tr('Contenido', 'Table of Contents')}**', ''];
    for (final (level, title) in headings) {
      final indent = '  ' * (level - minLevel).clamp(0, 5);
      final encoded = Uri.encodeComponent('#$title');
      lines.add('$indent- [$title](wikilink://$encoded)');
    }
    return lines.join('\n');
  }

  static String _calloutLabel(String kind) {
    return switch (kind) {
      'note' => tr('Nota', 'Note'),
      'abstract' || 'summary' || 'tldr' => tr('Resumen', 'Summary'),
      'info' => tr('Información', 'Info'),
      'todo' => tr('Por hacer', 'Todo'),
      'tip' || 'hint' => tr('Consejo', 'Tip'),
      'success' || 'check' || 'done' => tr('Éxito', 'Success'),
      'question' || 'help' || 'faq' => tr('Pregunta', 'Question'),
      'warning' || 'caution' || 'attention' => tr('Aviso', 'Warning'),
      'failure' || 'fail' || 'missing' => tr('Fallo', 'Failure'),
      'danger' || 'error' => tr('Peligro', 'Danger'),
      'bug' => tr('Error', 'Bug'),
      'example' => tr('Ejemplo', 'Example'),
      'quote' || 'cite' => tr('Cita', 'Quote'),
      _ => kind.isEmpty ? 'Note' : '${kind[0].toUpperCase()}${kind.substring(1)}',
    };
  }

  static String _calloutIcon(String kind) {
    return switch (kind) {
      'tip' || 'hint' => '💡',
      'success' || 'check' || 'done' => '✅',
      'question' || 'help' || 'faq' => '❓',
      'warning' || 'caution' || 'attention' => '⚠️',
      'danger' || 'error' || 'failure' || 'fail' || 'missing' => '⛔',
      'bug' => '🐞',
      'example' => '🧪',
      'quote' || 'cite' => '❝',
      'todo' => '☑️',
      'abstract' || 'summary' || 'tldr' => '📋',
      _ => 'ℹ️',
    };
  }

  /// Evaluates ```dataview blocks (`LIST`, `TABLE`, `TASK`).
  static String _evaluateDataviewBlocks(
    String input, {
    required String? vaultPath,
    required List<NoteSummary> notes,
  }) {
    final dvRe = RegExp(
      r'```dataview[ \t]*\n([\s\S]*?)```',
      caseSensitive: false,
    );
    return input.replaceAllMapped(dvRe, (m) {
      final query = (m.group(1) ?? '').trim();
      return _runDataviewQuery(query, vaultPath: vaultPath, notes: notes);
    });
  }

  static String _runDataviewQuery(
    String rawQuery, {
    required String? vaultPath,
    required List<NoteSummary> notes,
  }) {
    if (notes.isEmpty) {
      return '*${tr('Dataview: sin notas disponibles', 'Dataview: no notes available')}*';
    }

    // Normalize single-line queries by splitting before keywords.
    final normalized = rawQuery
        .replaceAllMapped(
          RegExp(r'\s+(FROM|WHERE|SORT|LIMIT)\b', caseSensitive: false),
          (m) => '\n${m.group(1)!.toUpperCase()}',
        )
        .trim();

    final lines = normalized
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      return '*${tr('Consulta Dataview vacía', 'Empty Dataview query')}*';
    }

    final head = lines.first;
    final headUpper = head.toUpperCase();
    String mode;
    List<String> fields = const [];

    if (headUpper.startsWith('LIST')) {
      mode = 'LIST';
    } else if (headUpper.startsWith('TABLE')) {
      mode = 'TABLE';
      final rest = head.substring(5).trim();
      if (rest.isNotEmpty) {
        fields = rest.split(',').map((f) => f.trim()).where((f) => f.isNotEmpty).toList();
      }
    } else if (headUpper.startsWith('TASK')) {
      mode = 'TASK';
    } else {
      return '*${tr('Tipo de consulta Dataview no compatible', 'Unsupported Dataview query type')}*';
    }

    String? fromClause;
    String? whereClause;
    String? sortField;
    bool sortDesc = false;
    int? limit;

    for (final line in lines.skip(1)) {
      final up = line.toUpperCase();
      if (up.startsWith('FROM ')) {
        fromClause = line.substring(5).trim();
      } else if (up.startsWith('WHERE ')) {
        whereClause = line.substring(6).trim();
      } else if (up.startsWith('SORT ')) {
        final parts = line.substring(5).trim().split(RegExp(r'\s+'));
        if (parts.isNotEmpty) sortField = parts.first.toLowerCase();
        if (parts.length > 1 && parts[1].toUpperCase() == 'DESC') {
          sortDesc = true;
        }
      } else if (up.startsWith('LIMIT ')) {
        limit = int.tryParse(line.substring(6).trim());
      }
    }

    // Filter notes by FROM
    var matched = notes.where((n) {
      if (fromClause == null || fromClause.isEmpty) return true;
      final fc = fromClause.trim();
      if (fc.startsWith('#')) {
        final tag = fc.substring(1).toLowerCase();
        return n.tags.any((t) => t.toLowerCase() == tag);
      }
      final folder = fc.replaceAll('"', '').replaceAll("'", '').toLowerCase();
      return n.path.toLowerCase().startsWith(folder) ||
          n.path.toLowerCase().contains('/$folder/');
    }).toList();

    // Filter notes by simple WHERE substring or tag/field equality
    if (whereClause != null && whereClause.isNotEmpty) {
      final wc = whereClause.toLowerCase();
      matched = matched.where((n) {
        if (wc.contains('contains(')) {
          final cm = RegExp(r'''contains\(\s*[^,]+,\s*["']([^"']+)["']\s*\)''').firstMatch(wc);
          if (cm != null) {
            final needle = cm.group(1)!.toLowerCase();
            return n.title.toLowerCase().contains(needle) ||
                n.path.toLowerCase().contains(needle) ||
                n.preview.toLowerCase().contains(needle) ||
                n.tags.any((t) => t.toLowerCase().contains(needle));
          }
        }
        return n.title.toLowerCase().contains(wc) ||
            n.path.toLowerCase().contains(wc) ||
            n.tags.any((t) => t.toLowerCase() == wc.replaceFirst('#', ''));
      }).toList();
    }

    // Sort
    matched.sort((a, b) {
      int cmp;
      if (sortField == 'file.mtime' || sortField == 'modified') {
        cmp = a.modifiedMs.compareTo(b.modifiedMs);
      } else if (sortField == 'file.path' || sortField == 'path') {
        cmp = a.path.toLowerCase().compareTo(b.path.toLowerCase());
      } else {
        cmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
      return sortDesc ? -cmp : cmp;
    });

    if (limit != null && limit > 0 && matched.length > limit) {
      matched = matched.sublist(0, limit);
    }

    if (matched.isEmpty) {
      return '*${tr('Dataview: 0 resultados', 'Dataview: 0 results')}*';
    }

    if (mode == 'LIST') {
      return matched
          .map((n) => '- [${n.title}](wikilink://${Uri.encodeComponent(n.path)})')
          .join('\n');
    }

    if (mode == 'TABLE') {
      final cols = fields.isEmpty ? [tr('Ruta', 'Path'), tr('Etiquetas', 'Tags')] : fields;
      final header = '| ${tr('Nota', 'File')} | ${cols.join(' | ')} |';
      final sep = '| --- | ${cols.map((_) => '---').join(' | ')} |';
      final rows = matched.map((n) {
        final vals = cols.map((f) {
          final fl = f.toLowerCase();
          if (fl == 'file.path' || fl == 'path' || fl == 'ruta') return n.path;
          if (fl == 'file.tags' || fl == 'tags' || fl == 'etiquetas') {
            return n.tags.map((t) => '#$t').join(' ');
          }
          if (fl == 'file.mtime' || fl == 'modified') {
            final dt = DateTime.fromMillisecondsSinceEpoch(n.modifiedMs);
            return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
          }
          if (fl == 'preview') return n.preview.replaceAll('|', '\\|');
          return '-';
        }).join(' | ');
        return '| [${n.title}](wikilink://${Uri.encodeComponent(n.path)}) | $vals |';
      });
      return [header, sep, ...rows].join('\n');
    }

    // TASK mode — reads matched note files from disk when vaultPath is provided.
    final taskLines = <String>[];
    if (vaultPath != null && vaultPath.isNotEmpty) {
      final sep = Platform.pathSeparator;
      for (final n in matched) {
        final file = File('$vaultPath$sep${n.path.split('/').join(sep)}');
        if (!file.existsSync()) continue;
        try {
          for (final l in file.readAsLinesSync()) {
            final tm = _taskRe.firstMatch(l);
            if (tm != null) {
              final mark = tm.group(1)!;
              final body = tm.group(2)!.trim();
              taskLines.add(
                '- [$mark] $body ([${n.title}](wikilink://${Uri.encodeComponent(n.path)}))',
              );
              if (limit != null && limit > 0 && taskLines.length >= limit) {
                return taskLines.join('\n');
              }
            }
          }
        } catch (_) {}
      }
    }
    return taskLines.isEmpty
        ? '*${tr('Dataview: sin tareas coincidentes', 'Dataview: no matching tasks')}*'
        : taskLines.join('\n');
  }
}
