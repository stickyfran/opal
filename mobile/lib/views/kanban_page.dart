import 'package:flutter/material.dart';
import '../bridge/vault_service.dart';
import '../services/i18n.dart';
import '../theme/jiyue_theme.dart';
import '../widgets/jiyue_controls.dart';
import '../widgets/jiyue_icon.dart';

class _KanbanCard {
  String text;
  bool done;
  _KanbanCard(this.text, this.done);
}

class _KanbanColumn {
  String title;
  List<_KanbanCard> cards;
  _KanbanColumn(this.title, this.cards);
}

/// Interactive Kanban Board view parsed from Markdown `## Column` headings
/// and `- [ ]` / `- [x]` list items.
class KanbanPage extends StatefulWidget {
  final String notePath;
  final String noteTitle;
  final String initialContent;
  final VaultService vaultService;
  final JiyueThemeColors colors;

  const KanbanPage({
    super.key,
    required this.notePath,
    required this.noteTitle,
    required this.initialContent,
    required this.vaultService,
    required this.colors,
  });

  @override
  State<KanbanPage> createState() => _KanbanPageState();
}

class _KanbanPageState extends State<KanbanPage> {
  String _preamble = '';
  final List<_KanbanColumn> _columns = [];
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _parse(widget.initialContent);
  }

  void _parse(String raw) {
    final text = raw.replaceAll('\r\n', '\n');
    final fmMatch = RegExp(r'^---\n[\s\S]*?\n---(?:\n|$)').firstMatch(text);
    final fm = fmMatch?.group(0) ?? '';
    final body = fmMatch != null ? text.substring(fm.length) : text;

    final intro = <String>[];
    for (final line in body.split('\n')) {
      final t = line.trim();
      if (t.startsWith('## ')) {
        _columns.add(_KanbanColumn(t.substring(3).trim(), []));
        continue;
      }
      if (_columns.isNotEmpty) {
        if (t.startsWith('- [x] ') || t.startsWith('- [X] ')) {
          _columns.last.cards.add(_KanbanCard(t.substring(6).trim(), true));
        } else if (t.startsWith('- [ ] ')) {
          _columns.last.cards.add(_KanbanCard(t.substring(6).trim(), false));
        } else if (t.startsWith('- ')) {
          _columns.last.cards.add(_KanbanCard(t.substring(2).trim(), false));
        }
      } else {
        intro.add(line);
      }
    }
    final introStr = intro.join('\n').trimRight();
    _preamble = introStr.isEmpty ? fm : '$fm$introStr\n';

    if (_columns.isEmpty) {
      _columns.addAll([
        _KanbanColumn(tr('Por hacer', 'To Do'), []),
        _KanbanColumn(tr('En curso', 'In Progress'), []),
        _KanbanColumn(tr('Hecho', 'Done'), []),
      ]);
    }
  }

  String _serialize() {
    final buf = StringBuffer();
    if (_preamble.isNotEmpty) {
      buf.write(_preamble);
      if (!_preamble.endsWith('\n')) buf.writeln();
      buf.writeln();
    }
    for (var i = 0; i < _columns.length; i++) {
      if (i > 0) buf.writeln();
      buf.writeln('## ${_columns[i].title}');
      for (final card in _columns[i].cards) {
        buf.writeln('- [${card.done ? 'x' : ' '}] ${card.text}');
      }
    }
    return buf.toString();
  }

  Future<void> _save() async {
    await widget.vaultService.saveNote(widget.notePath, _serialize());
    if (!mounted) return;
    setState(() => _dirty = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Tablero guardado', 'Board saved'))),
    );
  }

  Future<void> _addCardDialog(int colIdx) async {
    final ctrl = TextEditingController();
    final colors = widget.colors;
    String? text;
    try {
      text = await showDialog<String>(
        context: context,
        builder: (ctx) => JiyueDialog(
          colors: colors,
          icon: 'plus',
          title: tr('Nueva tarjeta', 'New Card'),
          content: JiyueTextField(
            colors: colors,
            controller: ctrl,
            autofocus: true,
            hintText: tr('Escribe la tarea...', 'Enter task...'),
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
              label: tr('Añadir', 'Add'),
              icon: 'check',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.sm,
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            ),
          ],
        ),
      );
    } finally {
      ctrl.dispose();
    }
    if (!mounted) return;
    if (text != null && text.isNotEmpty) {
      setState(() {
        _columns[colIdx].cards.add(_KanbanCard(text!, false));
        _dirty = true;
      });
    }
  }

  Future<void> _addColumnDialog() async {
    final ctrl = TextEditingController();
    final colors = widget.colors;
    String? name;
    try {
      name = await showDialog<String>(
        context: context,
        builder: (ctx) => JiyueDialog(
          colors: colors,
          icon: 'plus',
          title: tr('Nueva columna', 'New Column'),
          content: JiyueTextField(
            colors: colors,
            controller: ctrl,
            autofocus: true,
            hintText: tr('Nombre de la columna...', 'Column title...'),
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
              label: tr('Añadir', 'Add'),
              icon: 'check',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.sm,
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            ),
          ],
        ),
      );
    } finally {
      ctrl.dispose();
    }
    if (!mounted) return;
    if (name != null && name.isNotEmpty) {
      setState(() {
        _columns.add(_KanbanColumn(name!, []));
        _dirty = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: colors.panel,
        elevation: 0,
        leading: Center(
          child: JiyueIconButton(
            colors: colors,
            icon: 'chevron-left',
            onPressed: () => Navigator.of(context).pop(_dirty),
          ),
        ),
        title: Text(
          widget.noteTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: colors.textPrimary, fontSize: JiyueTokens.fontMd),
        ),
        actions: [
          Center(
            child: JiyueButton(
              colors: colors,
              label: tr('+ Columna', '+ Column'),
              icon: 'plus',
              kind: JiyueButtonKind.secondary,
              size: JiyueControlSize.xs,
              onPressed: _addColumnDialog,
            ),
          ),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: JiyueButton(
                colors: colors,
                label: _dirty ? tr('Guardar *', 'Save *') : tr('Guardar', 'Save'),
                icon: 'check',
                kind: JiyueButtonKind.primary,
                size: JiyueControlSize.xs,
                onPressed: _save,
              ),
            ),
          ),
        ],
      ),
      body: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(14),
        itemCount: _columns.length,
        itemBuilder: (ctx, ci) {
          final col = _columns[ci];
          return Container(
            width: 270,
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.panel,
              borderRadius: BorderRadius.circular(JiyueTokens.radiusMd),
              border: Border.all(color: colors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      col.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                        fontSize: JiyueTokens.fontMd,
                      ),
                    ),
                    Text(
                      '${col.cards.length}',
                      style: TextStyle(color: colors.textMuted, fontSize: JiyueTokens.fontXs),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.builder(
                    itemCount: col.cards.length,
                    itemBuilder: (_, ki) {
                      final card = col.cards[ki];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(JiyueTokens.radiusSm),
                          border: Border.all(color: colors.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              onTap: () => setState(() {
                                card.done = !card.done;
                                _dirty = true;
                              }),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  JiyueIcon(
                                    card.done ? 'checkbox' : 'square',
                                    color: card.done ? colors.accent : colors.textMuted,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      card.text,
                                      style: TextStyle(
                                        color: card.done ? colors.textMuted : colors.textPrimary,
                                        decoration: card.done ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (ci > 0)
                                  JiyueIconButton(
                                    colors: colors,
                                    icon: 'chevron-left',
                                    size: 26,
                                    iconSize: 13,
                                    onPressed: () => setState(() {
                                      _columns[ci - 1].cards.add(col.cards.removeAt(ki));
                                      _dirty = true;
                                    }),
                                  ),
                                if (ci + 1 < _columns.length)
                                  JiyueIconButton(
                                    colors: colors,
                                    icon: 'chevron-right',
                                    size: 26,
                                    iconSize: 13,
                                    onPressed: () => setState(() {
                                      _columns[ci + 1].cards.add(col.cards.removeAt(ki));
                                      _dirty = true;
                                    }),
                                  ),
                                JiyueIconButton(
                                  colors: colors,
                                  icon: 'trash',
                                  size: 26,
                                  iconSize: 13,
                                  danger: true,
                                  onPressed: () => setState(() {
                                    col.cards.removeAt(ki);
                                    _dirty = true;
                                  }),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                JiyueButton(
                  colors: colors,
                  label: tr('+ Añadir tarjeta', '+ Add Card'),
                  icon: 'plus',
                  kind: JiyueButtonKind.secondary,
                  size: JiyueControlSize.sm,
                  expand: true,
                  onPressed: () => _addCardDialog(ci),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
