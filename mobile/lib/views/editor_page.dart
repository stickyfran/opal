import '../services/i18n.dart';
import 'package:flutter/material.dart';
import '../bridge/vault_service.dart';
import '../theme/jiyue_theme.dart';
import '../theme/theme_provider.dart';
import '../widgets/ai_polish_sheet.dart';
import '../widgets/jiyue_controls.dart';
import '../widgets/jiyue_icon.dart';

class EditorPage extends StatefulWidget {
  final String notePath;
  final String initialContent;
  final ThemeProvider themeProvider;
  final VaultService vaultService;

  const EditorPage({
    super.key,
    required this.notePath,
    required this.initialContent,
    required this.themeProvider,
    required this.vaultService,
  });

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late TextEditingController _controller;
  bool _saving = false;
  bool _focusMode = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialContent);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await widget.vaultService.saveNote(
      widget.notePath,
      _controller.text,
    );
    if (mounted) {
      setState(() => _saving = false);
      if (ok) {
        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Error al guardar; revisa permisos', 'Save failed; check write permissions'))),
        );
      }
    }
  }

  void _insertMarkdown(String prefix, [String suffix = '']) {
    final text = _controller.text;
    final selection = _controller.selection;
    if (selection.start < 0) {
      _controller.text = '$text$prefix$suffix';
      return;
    }
    final selectedText = text.substring(selection.start, selection.end);
    final newText = text.replaceRange(
      selection.start,
      selection.end,
      '$prefix$selectedText$suffix',
    );
    _controller.text = newText;
    _controller.selection = TextSelection.collapsed(
      offset: selection.start + prefix.length + selectedText.length,
    );
  }

  void _openAiPolish([String? customText]) {
    final text = _controller.text;
    final selection = _controller.selection;
    final bool hasSelection =
        selection.isValid &&
        !selection.isCollapsed &&
        selection.start >= 0 &&
        selection.end <= text.length;
    final targetText =
        customText ??
        (hasSelection ? text.substring(selection.start, selection.end) : text);

    if (targetText.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('La nota está vacía', 'Note is empty'))),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AiPolishSheet(
        initialText: targetText,
        vaultService: widget.vaultService,
        themeProvider: widget.themeProvider,
        onApply: (polished, isReplace) {
          if (isReplace) {
            if (hasSelection && customText == null) {
              final newText = text.replaceRange(
                selection.start,
                selection.end,
                polished,
              );
              _controller.text = newText;
              _controller.selection = TextSelection.collapsed(
                offset: selection.start + polished.length,
              );
            } else {
              _controller.text = polished;
              _controller.selection = TextSelection.collapsed(
                offset: polished.length,
              );
            }
          } else {
            if (hasSelection && customText == null) {
              final insertOffset = selection.end;
              final newText =
                  '${text.substring(0, insertOffset)}\n\n$polished\n${text.substring(insertOffset)}';
              _controller.text = newText;
              _controller.selection = TextSelection.collapsed(
                offset: insertOffset + polished.length + 3,
              );
            } else {
              final newText = '${_controller.text}\n\n$polished';
              _controller.text = newText;
              _controller.selection = TextSelection.collapsed(
                offset: newText.length,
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

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        backgroundColor: colors.panel,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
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
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ),
        title: Text(
          widget.notePath,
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
            icon: 'focus-2',
            size: 32,
            iconSize: 17,
            tooltip: _focusMode
                ? tr('Salir del modo enfoque', 'Exit Focus Mode')
                : tr('Modo enfoque', 'Focus Mode'),
            onPressed: () => setState(() => _focusMode = !_focusMode),
          ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: JiyueButton(
                colors: colors,
                label: _saving ? tr('Guardando', 'Saving') : tr('Listo', 'Done'),
                icon: 'check',
                loading: _saving,
                kind: JiyueButtonKind.primary,
                size: JiyueControlSize.xs,
                onPressed: _saving ? null : _save,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // 快捷编辑栏 (hidden in Focus Mode)
          if (!_focusMode)
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: colors.panel,
              border: Border(
                bottom: BorderSide(color: colors.borderSubtle, width: 1),
              ),
            ),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _aiToolButton(colors, () => _openAiPolish()),
                _toolButton(
                  '[[ ]]',
                  tr('Enlace', 'Link'),
                  () => _insertMarkdown('[[', ']]'),
                  colors,
                ),
                _toolButton('#', tr('H1', 'H1'), () => _insertMarkdown('# '), colors),
                _toolButton('##', tr('H2', 'H2'), () => _insertMarkdown('## '), colors),
                _toolButton(
                  '- [ ]',
                  tr('Tarea', 'Task'),
                  () => _insertMarkdown('- [ ] '),
                  colors,
                ),
                _toolButton(
                  '**B**',
                  tr('Negrita', 'Bold'),
                  () => _insertMarkdown('**', '**'),
                  colors,
                ),
                _toolButton(
                  '`code`',
                  tr('Código', 'Code'),
                  () => _insertMarkdown('`', '`'),
                  colors,
                ),
                _toolButton(tr('> Cita', '> Quote'), tr('Cita', 'Quote'), () => _insertMarkdown('> '), colors),
              ],
            ),
          ),
          // 正文多行输入框
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: _focusMode ? 24 : 16,
                vertical: _focusMode ? 20 : 12,
              ),
              child: TextField(
                controller: _controller,
                maxLines: null,
                expands: true,
                cursorColor: colors.accent,
                keyboardType: TextInputType.multiline,
                contextMenuBuilder: (context, editableTextState) {
                  final List<ContextMenuButtonItem> buttonItems =
                      editableTextState.contextMenuButtonItems;
                  buttonItems.insert(
                    0,
                    ContextMenuButtonItem(
                      label: tr('IA', 'AI'),
                      onPressed: () {
                        editableTextState.hideToolbar();
                        _openAiPolish();
                      },
                    ),
                  );
                  return AdaptiveTextSelectionToolbar.buttonItems(
                    anchors: editableTextState.contextMenuAnchors,
                    buttonItems: buttonItems,
                  );
                },
                style: TextStyle(
                  fontSize: JiyueTokens.fontMd,
                  height: 1.65,
                  color: colors.textPrimary,
                  fontFamily: 'monospace',
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: tr('Empieza a escribir (admite Markdown y [[enlaces]])...', 'Start writing (supports Markdown & [[wikilinks]])...'),
                  hintStyle: TextStyle(
                    fontSize: JiyueTokens.fontBase,
                    color: colors.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _aiToolButton(JiyueThemeColors colors, VoidCallback onTap) {
    final radius = BorderRadius.circular(JiyueTokens.radiusSm);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          splashColor: colors.active,
          highlightColor: colors.hover,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              border: Border.all(
                color: colors.accent.withAlpha(90),
                width: 1,
              ),
              borderRadius: radius,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                JiyueIcon('sparkles', color: colors.accent, size: 12),
                const SizedBox(width: 4),
                Text(
                  tr('IA', 'AI'),
                  style: TextStyle(
                    fontSize: JiyueTokens.fontSm,
                    fontWeight: FontWeight.w600,
                    color: colors.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolButton(
    String label,
    String tooltip,
    VoidCallback onTap,
    JiyueThemeColors colors,
  ) {
    final radius = BorderRadius.circular(JiyueTokens.radiusSm);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            splashColor: colors.active,
            highlightColor: colors.hover,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.elevated,
                borderRadius: radius,
                border: Border.all(color: colors.borderSubtle, width: 1),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: JiyueTokens.fontSm,
                  fontWeight: FontWeight.w500,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
