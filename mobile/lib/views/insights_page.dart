import 'package:flutter/material.dart';
import '../bridge/vault_service.dart';
import '../models/note.dart';
import '../services/i18n.dart';
import '../theme/jiyue_theme.dart';
import '../theme/theme_provider.dart';
import '../widgets/jiyue_controls.dart';
import 'reader_page.dart';

/// Vault Insights & Analytics screen (1:1 parity with desktop `insights.rs`):
/// Note totals, word counts, top tags, most-connected hubs, orphan notes, and broken links.
class InsightsPage extends StatefulWidget {
  final VaultService vaultService;
  final JiyueThemeColors colors;
  final ThemeProvider? themeProvider;

  const InsightsPage({
    super.key,
    required this.vaultService,
    required this.colors,
    this.themeProvider,
  });

  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  List<NoteSummary> _notes = const [];
  Map<String, int> _tagCounts = {};
  List<(String, String, int)> _hubs = [];
  List<(String, String)> _orphans = [];
  List<(String, String, String)> _broken = [];
  int _totalWords = 0;
  int _totalLinks = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final notes = await widget.vaultService.listNotes();
    final tags = <String, int>{};
    final titleToPath = <String, String>{};
    for (final s in notes) {
      titleToPath[s.title.toLowerCase()] = s.path;
      for (final t in s.tags) {
        tags[t] = (tags[t] ?? 0) + 1;
      }
    }

    final inCount = <String, int>{};
    final outCount = <String, int>{};
    final broken = <(String, String, String)>[];
    var words = 0;
    var links = 0;

    for (final s in notes) {
      final detail = await widget.vaultService.getNote(s.path);
      if (detail == null) continue;
      words += detail.content.trim().isEmpty
          ? 0
          : detail.content.trim().split(RegExp(r'\s+')).length;
      for (final raw in detail.wikilinks) {
        final target = raw.split('|').first.split('#').first.trim();
        if (target.isEmpty) continue;
        links++;
        outCount[s.path] = (outCount[s.path] ?? 0) + 1;
        final dest = titleToPath[target.toLowerCase()];
        if (dest != null) {
          if (dest != s.path) {
            inCount[dest] = (inCount[dest] ?? 0) + 1;
          }
        } else {
          broken.add((s.path, s.title, target));
        }
      }
    }

    final hubs = <(String, String, int)>[];
    final orphans = <(String, String)>[];
    for (final s in notes) {
      final deg = (outCount[s.path] ?? 0) + (inCount[s.path] ?? 0);
      if (deg == 0) {
        orphans.add((s.path, s.title));
      } else {
        hubs.add((s.path, s.title, deg));
      }
    }
    hubs.sort((a, b) => b.$3.compareTo(a.$3));

    if (mounted) {
      setState(() {
        _notes = notes;
        _tagCounts = tags;
        _hubs = hubs.take(10).toList();
        _orphans = orphans.take(24).toList();
        _broken = broken.take(20).toList();
        _totalWords = words;
        _totalLinks = links;
        _loading = false;
      });
    }
  }

  void _openNote(String path) {
    final tp = widget.themeProvider;
    if (tp == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderPage(
          notePath: path,
          themeProvider: tp,
          vaultService: widget.vaultService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final sortedTags = _tagCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final avg = _notes.isEmpty ? 0 : _totalWords ~/ _notes.length;

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: colors.panel,
        elevation: 0,
        leading: Center(
          child: JiyueIconButton(
            colors: colors,
            icon: 'chevron-left',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        title: Text(
          tr('Estadísticas de la bóveda', 'Vault Insights'),
          style: TextStyle(color: colors.textPrimary, fontSize: JiyueTokens.fontMd),
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: colors.accent))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    _metricCard(colors, tr('Notas', 'Notes'), '${_notes.length}'),
                    const SizedBox(width: 10),
                    _metricCard(colors, tr('Palabras', 'Words'), '$_totalWords'),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _metricCard(colors, tr('Promedio/nota', 'Avg Words'), '$avg'),
                    const SizedBox(width: 10),
                    _metricCard(colors, tr('Enlaces', 'Links'), '$_totalLinks'),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _metricCard(colors, tr('Huérfanas', 'Orphans'), '${_orphans.length}'),
                    const SizedBox(width: 10),
                    _metricCard(colors, tr('Rotos', 'Broken'), '${_broken.length}'),
                  ],
                ),
                const SizedBox(height: 18),
                JiyueSectionHeader(
                  colors: colors,
                  title: tr('Etiquetas principales', 'Top Tags'),
                ),
                if (sortedTags.isEmpty)
                  Text(
                    tr('Sin etiquetas todavía', 'No tags yet'),
                    style: TextStyle(color: colors.textMuted),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: sortedTags.take(12).map((e) {
                      return JiyueTagChip(
                        colors: colors,
                        label: '#${e.key} (${e.value})',
                      );
                    }).toList(),
                  ),
                if (_hubs.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  JiyueSectionHeader(
                    colors: colors,
                    title: tr('Notas más conectadas', 'Most Connected Notes'),
                  ),
                  ..._hubs.map(
                    (h) => JiyueSectionCard(
                      colors: colors,
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      onTap: () => _openNote(h.$1),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              h.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: colors.textPrimary, fontSize: JiyueTokens.fontSm),
                            ),
                          ),
                          Text(
                            '${h.$3} ${tr('enlaces', 'links')}',
                            style: TextStyle(color: colors.accent, fontSize: JiyueTokens.fontXs),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (_orphans.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  JiyueSectionHeader(
                    colors: colors,
                    title: tr('Notas huérfanas', 'Orphan Notes'),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _orphans
                        .map(
                          (o) => JiyueTagChip(
                            colors: colors,
                            label: o.$2,
                            onTap: () => _openNote(o.$1),
                          ),
                        )
                        .toList(),
                  ),
                ],
                if (_broken.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  JiyueSectionHeader(
                    colors: colors,
                    title: tr('Enlaces rotos', 'Broken Links'),
                  ),
                  ..._broken.map(
                    (b) => JiyueSectionCard(
                      colors: colors,
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      onTap: () => _openNote(b.$1),
                      child: Text(
                        '${b.$2} → [[${b.$3}]]',
                        style: TextStyle(color: colors.textSecondary, fontSize: JiyueTokens.fontSm),
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _metricCard(JiyueThemeColors colors, String label, String value) {
    return Expanded(
      child: JiyueSectionCard(
        colors: colors,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: colors.accent,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(fontSize: JiyueTokens.fontXs, color: colors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
