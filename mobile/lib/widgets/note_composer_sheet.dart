import 'package:flutter/material.dart';
import '../bridge/vault_service.dart';
import '../models/note.dart';
import '../services/i18n.dart';
import '../theme/jiyue_theme.dart';
import '../views/trash_page.dart';
import 'jiyue_controls.dart';
import 'jiyue_icon.dart';

/// Modal sheet to Split a note by heading level OR Merge selected notes (1:1 with desktop `composer.rs`).
class NoteComposerSheet extends StatefulWidget {
  final String notePath;
  final String content;
  final VaultService vaultService;
  final JiyueThemeColors colors;

  const NoteComposerSheet({
    super.key,
    required this.notePath,
    required this.content,
    required this.vaultService,
    required this.colors,
  });

  static Future<bool> show(
    BuildContext context, {
    required String notePath,
    required String content,
    required VaultService vaultService,
    required JiyueThemeColors colors,
  }) async {
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NoteComposerSheet(
        notePath: notePath,
        content: content,
        vaultService: vaultService,
        colors: colors,
      ),
    );
    return res == true;
  }

  @override
  State<NoteComposerSheet> createState() => _NoteComposerSheetState();
}

class _NoteComposerSheetState extends State<NoteComposerSheet> {
  int _tab = 0; // 0 = Split, 1 = Merge
  int _level = 2;
  bool _replaceWithLinks = true;
  bool _trashMergedSources = false;
  bool _busy = false;
  List<NoteSummary> _allNotes = const [];
  final Set<String> _selectedPaths = {};

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  Future<void> _loadNotes() async {
    final list = await widget.vaultService.listNotes();
    if (mounted) {
      setState(() {
        _allNotes = list.where((n) => n.path != widget.notePath).toList();
      });
    }
  }

  Future<void> _split() async {
    setState(() => _busy = true);
    final prefix = '${'#' * _level} ';
    final lines = widget.content.replaceAll('\r\n', '\n').split('\n');
    final intro = <String>[];
    final sections = <(String, List<String>)>[];

    for (final line in lines) {
      if (line.startsWith(prefix)) {
        sections.add((line.substring(prefix.length).trim(), []));
      } else if (sections.isNotEmpty) {
        sections.last.$2.add(line);
      } else {
        intro.add(line);
      }
    }

    var created = 0;
    final links = <String>[];
    for (final (title, bodyLines) in sections) {
      if (title.isEmpty) continue;
      final body = '# $title\n\n${bodyLines.join('\n').trim()}\n';
      final note = await widget.vaultService.createNote(title, body);
      if (note != null) {
        created++;
        links.add('- [[$title]]');
      }
    }

    if (_replaceWithLinks && created > 0) {
      final header = intro.join('\n').trimRight();
      final replacement = header.isEmpty
          ? '${links.join('\n')}\n'
          : '$header\n\n${links.join('\n')}\n';
      await widget.vaultService.saveNote(widget.notePath, replacement);
    }

    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          created > 0
              ? tr('Se crearon $created notas nuevas', 'Created $created new notes')
              : tr('No se encontraron encabezados de ese nivel', 'No headings of that level found'),
        ),
      ),
    );
    Navigator.of(context).pop(created > 0);
  }

  Future<void> _merge() async {
    if (_selectedPaths.isEmpty) return;
    setState(() => _busy = true);
    final buf = StringBuffer(widget.content.trimRight());
    var merged = 0;
    for (final p in _selectedPaths) {
      final detail = await widget.vaultService.getNote(p);
      if (detail == null) continue;
      buf.write('\n\n---\n\n');
      final body = detail.content.trim();
      if (!body.startsWith('#')) {
        buf.write('# ${detail.title}\n\n');
      }
      buf.write(body);
      merged++;
    }
    buf.writeln();
    await widget.vaultService.saveNote(widget.notePath, buf.toString());
    if (_trashMergedSources) {
      for (final p in _selectedPaths) {
        await TrashService.moveToTrash(widget.vaultService.vaultPath, p);
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('$merged notas combinadas', '$merged notes merged'))),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return JiyueModalSheet(
      colors: colors,
      icon: 'file-plus',
      title: tr('Compositor de notas', 'Note Composer'),
      subtitle: tr('Divide o combina notas fácilmente.', 'Split or merge notes easily.'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JiyueSegmented(
            colors: colors,
            fullWidth: true,
            selectedIndex: _tab,
            items: [
              (tr('Dividir', 'Split'), null),
              (tr('Combinar', 'Merge'), null),
            ],
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 14),
          if (_tab == 0) ...[
            JiyueSegmented(
              colors: colors,
              fullWidth: true,
              selectedIndex: _level - 1,
              items: const [
                ('H1', null),
                ('H2', null),
                ('H3', null),
              ],
              onChanged: (i) => setState(() => _level = i + 1),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () => setState(() => _replaceWithLinks = !_replaceWithLinks),
              child: Row(
                children: [
                  JiyueIcon(
                    _replaceWithLinks ? 'checkbox' : 'square',
                    color: _replaceWithLinks ? colors.accent : colors.textMuted,
                    size: 17,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr('Reemplazar secciones con enlaces [[wikilink]]', 'Replace sections with [[wikilink]] references'),
                      style: TextStyle(color: colors.textPrimary, fontSize: JiyueTokens.fontSm),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            JiyueButton(
              colors: colors,
              label: tr('Dividir nota ahora', 'Split Note Now'),
              icon: 'layout-columns',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.md,
              loading: _busy,
              expand: true,
              onPressed: _busy ? null : _split,
            ),
          ] else ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: _allNotes.isEmpty
                  ? Text(tr('No hay otras notas para combinar.', 'No other notes to merge.'), style: TextStyle(color: colors.textMuted))
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: _allNotes.length,
                      itemBuilder: (_, i) {
                        final n = _allNotes[i];
                        final checked = _selectedPaths.contains(n.path);
                        return InkWell(
                          onTap: () => setState(() {
                            if (checked) {
                              _selectedPaths.remove(n.path);
                            } else {
                              _selectedPaths.add(n.path);
                            }
                          }),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                JiyueIcon(
                                  checked ? 'checkbox' : 'square',
                                  color: checked ? colors.accent : colors.textMuted,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    n.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: colors.textPrimary, fontSize: JiyueTokens.fontSm),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: () => setState(() => _trashMergedSources = !_trashMergedSources),
              child: Row(
                children: [
                  JiyueIcon(
                    _trashMergedSources ? 'checkbox' : 'square',
                    color: _trashMergedSources ? colors.accent : colors.textMuted,
                    size: 17,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr('Mover notas origen a papelera', 'Move source notes to Trash'),
                      style: TextStyle(color: colors.textSecondary, fontSize: JiyueTokens.fontSm),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            JiyueButton(
              colors: colors,
              label: tr('Combinar (${_selectedPaths.length})', 'Merge (${_selectedPaths.length})'),
              icon: 'check',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.md,
              loading: _busy,
              expand: true,
              onPressed: (_busy || _selectedPaths.isEmpty) ? null : _merge,
            ),
          ],
        ],
      ),
    );
  }
}
