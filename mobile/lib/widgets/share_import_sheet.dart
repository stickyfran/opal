import '../services/i18n.dart';
import 'package:flutter/material.dart';
import '../bridge/vault_service.dart';
import '../models/note.dart';
import '../theme/jiyue_theme.dart';
import 'jiyue_controls.dart';
import 'jiyue_icon.dart';

enum _ShareTarget { inbox, todo, daily }

class ShareImportSheet extends StatefulWidget {
  final SharedPayload payload;
  final VaultService vaultService;
  final JiyueThemeColors colors;
  final VoidCallback onImported;

  const ShareImportSheet({
    super.key,
    required this.payload,
    required this.vaultService,
    required this.colors,
    required this.onImported,
  });

  static Future<void> show(
    BuildContext context, {
    required SharedPayload payload,
    required VaultService vaultService,
    required JiyueThemeColors colors,
    required VoidCallback onImported,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ShareImportSheet(
        payload: payload,
        vaultService: vaultService,
        colors: colors,
        onImported: onImported,
      ),
    );
  }

  @override
  State<ShareImportSheet> createState() => _ShareImportSheetState();
}

class _ShareImportSheetState extends State<ShareImportSheet> {
  late final TextEditingController _textCtrl;
  _ShareTarget _target = _ShareTarget.inbox;
  bool _saving = false;

  bool get _hasFiles => widget.payload.filePaths.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _textCtrl = TextEditingController(text: widget.payload.text);
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);

    try {
      final noteText = _textCtrl.text.trim();
      if (_hasFiles) {
        var successCount = 0;
        String? lastError;
        for (var i = 0; i < widget.payload.filePaths.length; i++) {
          final path = widget.payload.filePaths[i];
          final res = await widget.vaultService.importFileToInbox(
            path,
            noteText: i == 0 ? noteText : '',
          );
          if (res.success) {
            successCount++;
          } else {
            lastError = res.message;
          }
        }
        if (mounted) {
          Navigator.of(context).pop();
          widget.onImported();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                successCount > 0
                    ? tr('$successCount archivos guardados', 'Saved $successCount shared files')
                    : (lastError ?? tr('Error al importar archivos', 'Failed to import shared files')),
              ),
            ),
          );
        }
        return;
      }

      if (noteText.isEmpty) {
        if (mounted) Navigator.of(context).pop();
        return;
      }

      switch (_target) {
        case _ShareTarget.inbox:
          await widget.vaultService.appendToInbox(noteText, asTodo: false);
          break;
        case _ShareTarget.todo:
          await widget.vaultService.appendToInbox(noteText, asTodo: true);
          break;
        case _ShareTarget.daily:
          await widget.vaultService.appendToDaily(noteText);
          break;
      }

      if (mounted) {
        Navigator.of(context).pop();
        widget.onImported();
        final label = switch (_target) {
          _ShareTarget.inbox => tr('Capturas', 'Captures'),
          _ShareTarget.todo => tr('Tareas', 'Todos'),
          _ShareTarget.daily => tr('Nota diaria', 'Daily Note'),
        };
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Guardado en $label', 'Saved to $label'))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return JiyueModalSheet(
      colors: colors,
      icon: _hasFiles ? 'photo' : 'bolt',
      title: _hasFiles ? tr('Importar archivos compartidos', 'Import Shared Files') : tr('Guardar en Opal', 'Save to Opal'),
      subtitle: _hasFiles
          ? tr('${widget.payload.filePaths.length} archivos se guardarán en adjuntos', '${widget.payload.filePaths.length} files will be saved to attachments')
          : tr('Edita antes de guardar en capturas, tareas o nota diaria', 'Edit and save to captures, todos, or daily note'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_hasFiles) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.elevated,
                borderRadius: BorderRadius.circular(JiyueTokens.radiusMd),
                border: Border.all(color: colors.borderSubtle, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: widget.payload.filePaths.map((p) {
                  final name = p.split(RegExp(r'[/\\]')).last;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        JiyueIcon('file-text', color: colors.accent, size: 14),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: JiyueTokens.fontSm,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
          ],
          JiyueTextField(
            colors: colors,
            controller: _textCtrl,
            maxLines: 4,
            label: _hasFiles ? tr('Nota (opcional)', 'Note (optional)') : tr('Contenido', 'Content'),
            hintText: _hasFiles ? tr('Añade una nota para estos archivos...', 'Add a note for these files...') : tr('Texto compartido...', 'Shared text...'),
          ),
          if (!_hasFiles) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                JiyueChoiceChip(
                  colors: colors,
                  label: tr('Capturas', 'Captures'),
                  icon: 'bulb',
                  selected: _target == _ShareTarget.inbox,
                  onTap: () => setState(() => _target = _ShareTarget.inbox),
                ),
                const SizedBox(width: 6),
                JiyueChoiceChip(
                  colors: colors,
                  label: tr('Tarea', 'Task'),
                  icon: 'checkbox',
                  selected: _target == _ShareTarget.todo,
                  onTap: () => setState(() => _target = _ShareTarget.todo),
                ),
                const SizedBox(width: 6),
                JiyueChoiceChip(
                  colors: colors,
                  label: tr('Nota diaria', 'Daily Note'),
                  icon: 'calendar',
                  selected: _target == _ShareTarget.daily,
                  onTap: () => setState(() => _target = _ShareTarget.daily),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          JiyueButton(
            colors: colors,
            label: _hasFiles ? tr('Importar', 'Import') : tr('Guardar', 'Save'),
            icon: 'check',
            kind: JiyueButtonKind.primary,
            size: JiyueControlSize.lg,
            loading: _saving,
            expand: true,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
