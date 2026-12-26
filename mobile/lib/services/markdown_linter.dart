import 'i18n.dart';

class LintIssue {
  final int line;
  final String message;
  final bool isError;
  final bool fixable;

  LintIssue({
    required this.line,
    required this.message,
    this.isError = false,
    this.fixable = false,
  });
}

/// Markdown linter + safe auto-fix (Noteriv parity).
class MarkdownLinter {
  static List<LintIssue> lint(String markdown, Set<String> knownTitles) {
    final issues = <LintIssue>[];
    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    var inFence = false;
    var fenceStart = 0;
    var blankRun = 0;
    var h1Count = 0;
    final seenHeadings = <String>{};

    for (var i = 0; i < lines.length; i++) {
      final ln = i + 1;
      final line = lines[i];
      final trimmed = line.trim();

      if (trimmed.startsWith('```') || trimmed.startsWith('~~~')) {
        if (!inFence) {
          inFence = true;
          fenceStart = ln;
        } else {
          inFence = false;
        }
        blankRun = 0;
        continue;
      }
      if (inFence) continue;

      if (line.endsWith(' ') || line.endsWith('\t')) {
        issues.add(LintIssue(
          line: ln,
          message: tr('Espacios al final de línea', 'Trailing whitespace'),
          fixable: true,
        ));
      }

      if (trimmed.isEmpty) {
        blankRun++;
        if (blankRun == 3) {
          issues.add(LintIssue(
            line: ln,
            message: tr('Más de 2 líneas en blanco seguidas', 'More than 2 consecutive blank lines'),
            fixable: true,
          ));
        }
        continue;
      }
      blankRun = 0;

      final hMatch = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(line);
      if (hMatch != null) {
        final level = hMatch.group(1)!.length;
        final text = hMatch.group(2)!.trim().toLowerCase();
        if (level == 1) {
          h1Count++;
          if (h1Count > 1) {
            issues.add(LintIssue(
              line: ln,
              message: tr('Múltiples encabezados H1', 'Multiple H1 headings'),
            ));
          }
        }
        if (!seenHeadings.add(text)) {
          issues.add(LintIssue(
            line: ln,
            message: tr('Encabezado duplicado: $text', 'Duplicate heading: $text'),
          ));
        }
      } else if (RegExp(r'^#{2,6}[^#\s]').hasMatch(trimmed)) {
        issues.add(LintIssue(
          line: ln,
          message: tr('Falta espacio tras #', 'Missing space after #'),
          fixable: true,
        ));
      }

      if (line.contains('[]()')) {
        issues.add(LintIssue(
          line: ln,
          message: tr('Enlace vacío []()', 'Empty link []()'),
          isError: true,
        ));
      }

      if (knownTitles.isNotEmpty) {
        for (final m in RegExp(r'\[\[([^\]]+)\]\]').allMatches(line)) {
          final target = m.group(1)!.split('|').first.split('#').first.trim();
          if (target.isNotEmpty && !knownTitles.contains(target.toLowerCase())) {
            issues.add(LintIssue(
              line: ln,
              message: tr('Enlace roto: [[$target]]', 'Broken link: [[$target]]'),
            ));
          }
        }
      }
    }

    if (inFence) {
      issues.add(LintIssue(
        line: fenceStart,
        message: tr('Bloque de código sin cerrar', 'Unclosed fenced code block'),
        isError: true,
      ));
    }
    return issues;
  }

  static String autoFix(String markdown) {
    final out = <String>[];
    var inFence = false;
    var blankRun = 0;

    for (final raw in markdown.replaceAll('\r\n', '\n').split('\n')) {
      final t = raw.trimLeft();
      if (t.startsWith('```') || t.startsWith('~~~')) {
        inFence = !inFence;
        blankRun = 0;
        out.add(raw);
        continue;
      }
      if (inFence) {
        out.add(raw);
        continue;
      }
      var clean = raw.replaceFirst(RegExp(r'[ \t]+$'), '');
      if (clean.trim().isEmpty) {
        blankRun++;
        if (blankRun <= 2) out.add('');
        continue;
      }
      blankRun = 0;
      clean = clean.replaceFirstMapped(
        RegExp(r'^(#{2,6})([^#\s])'),
        (m) => '${m.group(1)} ${m.group(2)}',
      );
      out.add(clean);
    }
    return out.join('\n');
  }
}
