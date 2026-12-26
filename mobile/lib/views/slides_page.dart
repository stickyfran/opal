import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../services/i18n.dart';
import '../services/markdown_preprocess.dart';
import '../theme/jiyue_theme.dart';
import '../widgets/jiyue_controls.dart';

/// Full-screen swipeable Markdown presentation viewer (Noteriv Slide Mode parity).
/// Splits the note on horizontal rules (`---`) outside YAML frontmatter and
/// fenced code blocks, and extracts speaker notes (`Note:` / `<!-- notes: ... -->`).
class SlidesPage extends StatefulWidget {
  final String title;
  final String content;
  final JiyueThemeColors colors;

  const SlidesPage({
    super.key,
    required this.title,
    required this.content,
    required this.colors,
  });

  /// Splits raw Markdown into `(body, speakerNotes)` pairs.
  static List<(String, String?)> splitSlidesWithNotes(String raw) {
    var text = raw.replaceAll('\r\n', '\n');
    // Remove YAML frontmatter
    text = text.replaceFirst(
      RegExp(r'^---\n[\s\S]*?\n---(?:\n|$)'),
      '',
    );

    final chunks = <List<String>>[[]];
    var inFence = false;

    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.startsWith('```') || trimmed.startsWith('~~~')) {
        inFence = !inFence;
        chunks.last.add(line);
        continue;
      }
      if (!inFence && RegExp(r'^-{3,}$').hasMatch(trimmed)) {
        chunks.add([]);
        continue;
      }
      chunks.last.add(line);
    }

    final slides = <(String, String?)>[];
    for (final chunk in chunks) {
      final bodyLines = <String>[];
      final noteLines = <String>[];
      for (final l in chunk) {
        final t = l.trim();
        if (t.startsWith('Note:') || t.startsWith('note:')) {
          noteLines.add(t.substring(5).trim());
        } else {
          final cm = RegExp(r'^<!--\s*notes?:\s*([\s\S]*?)\s*-->$', caseSensitive: false).firstMatch(t);
          if (cm != null) {
            noteLines.add(cm.group(1)!.trim());
          } else {
            bodyLines.add(l);
          }
        }
      }
      final body = bodyLines.join('\n').trim();
      if (body.isNotEmpty) {
        slides.add((body, noteLines.isEmpty ? null : noteLines.join('\n')));
      }
    }

    if (slides.isEmpty) {
      return [(raw.trim().isEmpty ? tr('Sin contenido', 'No content') : raw.trim(), null)];
    }
    return slides;
  }

  /// Splits raw Markdown into individual slide bodies.
  static List<String> splitSlides(String raw) =>
      splitSlidesWithNotes(raw).map((e) => e.$1).toList();

  @override
  State<SlidesPage> createState() => _SlidesPageState();
}

class _SlidesPageState extends State<SlidesPage> {
  late final List<(String, String?)> _slides;
  late final PageController _pageController;
  int _currentIndex = 0;
  bool _showNotes = false;

  @override
  void initState() {
    super.initState();
    _slides = SlidesPage.splitSlidesWithNotes(widget.content);
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index < 0 || index >= _slides.length) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final total = _slides.length;
    final progress = total > 0 ? (_currentIndex + 1) / total : 1.0;

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: colors.panel,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: Center(
          child: JiyueIconButton(
            colors: colors,
            icon: 'x',
            size: 34,
            iconSize: 18,
            tooltip: tr('Cerrar presentación', 'Close presentation'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: JiyueTokens.fontMd,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
        actions: [
          JiyueIconButton(
            colors: colors,
            icon: 'file-text',
            size: 32,
            iconSize: 16,
            tooltip: tr('Notas del orador', 'Speaker Notes'),
            onPressed: () => setState(() => _showNotes = !_showNotes),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16, left: 6),
              child: Text(
                '${_currentIndex + 1} / $total',
                style: TextStyle(
                  fontSize: JiyueTokens.fontSm,
                  fontWeight: FontWeight.w600,
                  color: colors.textMuted,
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 3,
            backgroundColor: colors.borderSubtle,
            valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: total,
              onPageChanged: (i) => setState(() => _currentIndex = i),
              itemBuilder: (context, index) {
                final slideMd = MarkdownPreprocessor.process(_slides[index].$1);
                return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: MarkdownBody(
                  data: slideMd,
                  selectable: true,
                  styleSheet: MarkdownStyleSheet(
                    p: TextStyle(
                      fontSize: 19,
                      height: 1.65,
                      color: colors.textPrimary,
                    ),
                    h1: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                    h2: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                    h3: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                    code: TextStyle(
                      fontSize: 15,
                      fontFamily: 'monospace',
                      backgroundColor: colors.elevated,
                      color: colors.accent,
                    ),
                    codeblockDecoration: BoxDecoration(
                      color: colors.elevated,
                      borderRadius: BorderRadius.circular(JiyueTokens.radiusMd),
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    blockquoteDecoration: BoxDecoration(
                      color: colors.panel,
                      borderRadius: BorderRadius.circular(JiyueTokens.radiusSm),
                      border: Border(
                        left: BorderSide(color: colors.accent, width: 4),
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
                    tableCellsPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    listBullet: TextStyle(color: colors.accent, fontSize: 19),
                  ),
                ),
              ),
            ),
          );
        },
      ),
          ),
          if (_showNotes)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: colors.panel,
                border: Border(top: BorderSide(color: colors.borderSubtle)),
              ),
              child: Text(
                _slides[_currentIndex].$2 ??
                    tr('Sin notas del orador para esta diapositiva.', 'No speaker notes for this slide.'),
                style: TextStyle(fontSize: 13, color: colors.textSecondary, height: 1.45),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: colors.panel,
            border: Border(
              top: BorderSide(color: colors.borderSubtle, width: 1),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              JiyueButton(
                colors: colors,
                label: tr('Anterior', 'Previous'),
                icon: 'chevron-left',
                kind: JiyueButtonKind.secondary,
                size: JiyueControlSize.sm,
                onPressed: _currentIndex > 0 ? () => _goTo(_currentIndex - 1) : null,
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(total > 16 ? 16 : total, (si) {
                      final active = si == _currentIndex;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: InkWell(
                          onTap: () => _goTo(si),
                          borderRadius: BorderRadius.circular(4),
                          child: Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active ? colors.accent : colors.elevated,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '${si + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: active ? colors.onAccent : colors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              JiyueButton(
                colors: colors,
                label: tr('Siguiente', 'Next'),
                icon: 'chevron-right',
                kind: JiyueButtonKind.primary,
                size: JiyueControlSize.sm,
                onPressed:
                    _currentIndex < total - 1 ? () => _goTo(_currentIndex + 1) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
