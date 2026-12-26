import 'dart:io';
import 'package:flutter/material.dart';
import '../bridge/vault_service.dart';
import '../services/i18n.dart';
import '../theme/jiyue_theme.dart';
import '../widgets/jiyue_controls.dart';

/// Soft Trash / Recycle Bin stored under `<vaultPath>/.opal/trash/`.
class TrashService {
  static Directory _dir(String vaultPath) =>
      Directory('$vaultPath${Platform.pathSeparator}.opal${Platform.pathSeparator}trash');

  static Future<bool> moveToTrash(String vaultPath, String relPath) async {
    try {
      final sep = Platform.pathSeparator;
      final src = File('$vaultPath$sep${relPath.split('/').join(sep)}');
      if (!await src.exists()) return false;
      final dir = _dir(vaultPath);
      await dir.create(recursive: true);
      final ts = DateTime.now().millisecondsSinceEpoch;
      final base = relPath.split('/').last;
      final dest = File('${dir.path}$sep${ts}_$base');
      await src.copy(dest.path);
      await src.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<List<File>> listTrash(String vaultPath) async {
    final dir = _dir(vaultPath);
    if (!await dir.exists()) return const [];
    final out = <File>[];
    await for (final ent in dir.list()) {
      if (ent is File && ent.path.endsWith('.md')) out.add(ent);
    }
    out.sort((a, b) => b.path.compareTo(a.path));
    return out;
  }

  static Future<void> restore(String vaultPath, File trashed) async {
    final sep = Platform.pathSeparator;
    final name = trashed.path.split(sep).last;
    final cleanName = name.replaceFirst(RegExp(r'^\d+_'), '');
    final dest = File('$vaultPath$sep$cleanName');
    await trashed.copy(dest.path);
    await trashed.delete();
  }
}

class TrashPage extends StatefulWidget {
  final VaultService vaultService;
  final JiyueThemeColors colors;

  const TrashPage({
    super.key,
    required this.vaultService,
    required this.colors,
  });

  @override
  State<TrashPage> createState() => _TrashPageState();
}

class _TrashPageState extends State<TrashPage> {
  List<File> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final list = await TrashService.listTrash(widget.vaultService.vaultPath);
    if (mounted) {
      setState(() {
        _items = list;
        _loading = false;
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
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        title: Text(
          tr('Papelera (${_items.length})', 'Trash (${_items.length})'),
          style: TextStyle(color: colors.textPrimary, fontSize: JiyueTokens.fontMd),
        ),
        actions: [
          if (_items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: JiyueButton(
                  colors: colors,
                  label: tr('Vaciar', 'Empty'),
                  icon: 'trash',
                  kind: JiyueButtonKind.secondary,
                  size: JiyueControlSize.xs,
                  onPressed: () async {
                    for (final f in List<File>.from(_items)) {
                      if (await f.exists()) await f.delete();
                    }
                    await _reload();
                  },
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: colors.accent))
          : _items.isEmpty
              ? JiyueEmptyState(
                  colors: colors,
                  icon: 'trash',
                  title: tr('La papelera está vacía', 'Trash is empty'),
                  subtitle: tr('Las notas eliminadas aparecerán aquí.', 'Deleted notes appear here.'),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: _items.length,
                  itemBuilder: (_, i) {
                    final f = _items[i];
                    final base = f.path
                        .split(Platform.pathSeparator)
                        .last
                        .replaceFirst(RegExp(r'^\d+_'), '');
                    return JiyueSectionCard(
                      colors: colors,
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              base,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: colors.textPrimary),
                            ),
                          ),
                          const SizedBox(width: 8),
                          JiyueButton(
                            colors: colors,
                            label: tr('Restaurar', 'Restore'),
                            icon: 'refresh',
                            kind: JiyueButtonKind.secondary,
                            size: JiyueControlSize.xs,
                            onPressed: () async {
                              await TrashService.restore(widget.vaultService.vaultPath, f);
                              await _reload();
                            },
                          ),
                          const SizedBox(width: 6),
                          JiyueIconButton(
                            colors: colors,
                            icon: 'trash',
                            danger: true,
                            size: 28,
                            iconSize: 14,
                            onPressed: () async {
                              await f.delete();
                              await _reload();
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
