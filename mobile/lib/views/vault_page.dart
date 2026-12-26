import '../services/i18n.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import '../bridge/vault_service.dart';
import '../models/note.dart';
import '../services/platform_bridge.dart';
import '../theme/jiyue_theme.dart';
import '../theme/theme_provider.dart';
import '../widgets/bottom_bar.dart';
import '../widgets/daily_card.dart';
import '../widgets/jiyue_controls.dart';
import '../widgets/jiyue_icon.dart';
import '../widgets/note_card.dart';
import '../widgets/s3_config_sheet.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/share_import_sheet.dart';
import '../widgets/vault_switcher_sheet.dart';
import 'editor_page.dart';
import 'inbox_page.dart';
import 'reader_page.dart';

class VaultPage extends StatefulWidget {
  final ThemeProvider themeProvider;
  final VaultService vaultService;

  const VaultPage({
    super.key,
    required this.themeProvider,
    required this.vaultService,
  });

  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> {
  static const String _kAllFilter = '__opal_all__';
  static const String _kBookmarkedFilter = '__opal_bookmarked__';

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  int _currentTab = 0;
  List<NoteSummary> _notes = [];
  Set<String>? _contentSearchPaths;
  String _selectedFilter = _kAllFilter;
  String _searchQuery = '';
  bool _syncing = false;
  String? _lastVaultId;

  @override
  void initState() {
    super.initState();
    _lastVaultId = widget.vaultService.activeVault?.id;
    widget.vaultService.addListener(_onVaultChanged);
    PlatformBridge.setShareListener(_handleIncomingShare);
    _refreshNotes();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPendingShare();
    });
  }

  @override
  void dispose() {
    PlatformBridge.setShareListener(null);
    widget.vaultService.removeListener(_onVaultChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _checkPendingShare() async {
    final payload = await PlatformBridge.consumePendingShare();
    if (payload != null && mounted) {
      _handleIncomingShare(payload);
    }
  }

  void _handleIncomingShare(SharedPayload payload) {
    if (!mounted || payload.isEmpty) return;
    ShareImportSheet.show(
      context,
      payload: payload,
      vaultService: widget.vaultService,
      colors: widget.themeProvider.colors,
      onImported: () {
        _refreshNotes();
        if (mounted) {
          setState(() => _currentTab = 1);
        }
      },
    );
  }

  void _openRandomNote() {
    if (_notes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('No hay notas para elegir', 'No notes to pick from'))),
      );
      return;
    }
    final picked = _notes[Random().nextInt(_notes.length)];
    _openNoteReader(picked.path);
  }

  void _openNoteReader(String notePath) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => ReaderPage(
              notePath: notePath,
              themeProvider: widget.themeProvider,
              vaultService: widget.vaultService,
            ),
          ),
        )
        .then((_) => _refreshNotes());
  }

  void _onVaultChanged() {
    if (!mounted) return;
    final currentId = widget.vaultService.activeVault?.id;
    if (currentId != _lastVaultId) {
      _lastVaultId = currentId;
      _selectedFilter = _kAllFilter;
      _contentSearchPaths = null;
    }
    _refreshNotes();
  }

  Future<void> _refreshNotes() async {
    final list = await widget.vaultService.listNotes();
    if (mounted) {
      setState(() {
        _notes = list;
      });
    }
  }

  Future<void> _onSearchChanged(String raw) async {
    setState(() {
      _searchQuery = raw;
      if (raw.trim().isEmpty) {
        _contentSearchPaths = null;
      }
    });
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    final hits = await widget.vaultService.searchNotes(trimmed);
    if (mounted && _searchQuery.trim() == trimmed) {
      setState(() {
        _contentSearchPaths = hits.map((e) => e.path).toSet();
      });
    }
  }

  Future<void> _triggerSync() async {
    final active = widget.vaultService.activeVault;
    if (active == null || !active.hasRemoteSync) {
      await S3ConfigSheet.show(
        context,
        vaultService: widget.vaultService,
        colors: widget.themeProvider.colors,
      );
      return;
    }

    setState(() {
      _syncing = true;
    });

    final report = await widget.vaultService.executeSync();

    if (!mounted) return;
    setState(() {
      _syncing = false;
    });

    if (report.success) {
      await _refreshNotes();
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(report.message)),
      );
    }
  }

  List<String> _buildDynamicFilters() {
    final counts = <String, int>{};
    for (final note in _notes) {
      for (final tag in note.tags) {
        final clean = tag.trim();
        if (clean.isEmpty) continue;
        counts[clean] = (counts[clean] ?? 0) + 1;
      }
    }
    final sortedTags = counts.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        return cmp != 0 ? cmp : a.key.compareTo(b.key);
      });

    final topTags = sortedTags.take(15).map((e) => e.key);
    final hasBookmarks = widget.vaultService.bookmarks.isNotEmpty;

    return [
      _kAllFilter,
      if (hasBookmarks) _kBookmarkedFilter,
      ...topTags,
    ];
  }

  Future<void> _openVaultSwitcher() async {
    await VaultSwitcherSheet.show(
      context,
      vaultService: widget.vaultService,
      colors: widget.themeProvider.colors,
    );
  }

  Future<void> _openDailyQuickLog() async {
    final controller = TextEditingController();
    final colors = widget.themeProvider.colors;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return JiyueModalSheet(
          colors: colors,
          icon: 'calendar-event',
          title: tr('Añadir a la nota diaria', 'Append to Daily Note'),
          subtitle: tr('Se añade con hora a la nota de hoy', 'Appended with timestamp to today\'s note'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              JiyueTextField(
                colors: colors,
                controller: controller,
                autofocus: true,
                maxLines: 4,
                hintText: tr('Escribe una idea o tarea...', 'Write an idea or todo...'),
              ),
              const SizedBox(height: 14),
              JiyueButton(
                colors: colors,
                label: tr('Añadir a hoy', 'Append to Today'),
                icon: 'check',
                kind: JiyueButtonKind.primary,
                size: JiyueControlSize.lg,
                expand: true,
                onPressed: () async {
                  final text = controller.text.trim();
                  if (text.isNotEmpty) {
                    await widget.vaultService.appendToDaily(text);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    _refreshNotes();
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _createNewNote() async {
    final titleController = TextEditingController();
    final colors = widget.themeProvider.colors;

    final title = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return JiyueDialog(
          colors: colors,
          icon: 'file-plus',
          title: tr('Nueva nota', 'New Note'),
          content: JiyueTextField(
            colors: colors,
            controller: titleController,
            autofocus: true,
            label: tr('Título', 'Title'),
            hintText: tr('Escribe el título...', 'Enter note title...'),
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
              label: tr('Crear', 'Create'),
              icon: 'check',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.sm,
              onPressed: () =>
                  Navigator.of(ctx).pop(titleController.text.trim()),
            ),
          ],
        );
      },
    );

    if (title != null && title.isNotEmpty) {
      final note = await widget.vaultService.createNote(title, '# $title\n\n');
      if (note != null && mounted) {
        _refreshNotes();
        Navigator.of(context)
            .push(
              MaterialPageRoute(
                builder: (_) => EditorPage(
                  notePath: note.path,
                  initialContent: '# $title\n\n',
                  themeProvider: widget.themeProvider,
                  vaultService: widget.vaultService,
                ),
              ),
            )
            .then((_) => _refreshNotes());
      }
    }
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SettingsModalSheet(
        themeProvider: widget.themeProvider,
        vaultService: widget.vaultService,
        noteCount: _notes.length,
      ),
    ).then((_) {
      if (mounted) {
        setState(() => _currentTab = 0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.themeProvider.colors;
    final activeProfile = widget.vaultService.activeVault;
    final hasRemoteSync = activeProfile?.hasRemoteSync ?? false;
    final filterChips = _buildDynamicFilters();
    final activeFilter =
        filterChips.contains(_selectedFilter) ? _selectedFilter : _kAllFilter;

    final q = _searchQuery.trim().toLowerCase();
    final filteredNotes = _notes.where((n) {
      final matchesSearch =
          q.isEmpty ||
          n.title.toLowerCase().contains(q) ||
          n.path.toLowerCase().contains(q) ||
          n.preview.toLowerCase().contains(q) ||
          n.tags.any((t) => t.toLowerCase().contains(q)) ||
          (_contentSearchPaths?.contains(n.path) ?? false);

      final matchesFilter = switch (activeFilter) {
        _kAllFilter => true,
        _kBookmarkedFilter => widget.vaultService.isBookmarked(n.path),
        _ => n.tags.contains(activeFilter),
      };
      return matchesSearch && matchesFilter;
    }).toList();

    return Scaffold(
      backgroundColor: colors.canvas,
      appBar: AppBar(
        backgroundColor: colors.panel,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        titleSpacing: 16,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: JiyueDivider(colors: colors),
        ),
        title: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _openVaultSwitcher,
            borderRadius: BorderRadius.circular(JiyueTokens.radiusMd),
            splashColor: colors.active,
            highlightColor: colors.hover,
            child: Container(
              height: JiyueTokens.controlMd,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: colors.elevated,
                borderRadius: BorderRadius.circular(JiyueTokens.radiusMd),
                border: Border.all(color: colors.border, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/logo/icon-256.png',
                    width: 18,
                    height: 18,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      widget.vaultService.vaultName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: JiyueTokens.fontBase,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  JiyueIcon(
                    'selector',
                    color: colors.textMuted,
                    size: 13,
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: JiyueButton(
                colors: colors,
                label: hasRemoteSync
                    ? (_syncing ? tr('Sincronizando...', 'Syncing...') : tr('Sincronizar', 'Sync'))
                    : tr('Configurar sincronización', 'Configure Sync'),
                icon: hasRemoteSync ? 'refresh' : 'link',
                loading: _syncing,
                kind: JiyueButtonKind.secondary,
                size: JiyueControlSize.xs,
                onPressed: _syncing ? null : _triggerSync,
              ),
            ),
          ),
        ],
      ),
      body: _currentTab == 1
          ? InboxPage(
              vaultService: widget.vaultService,
              colors: colors,
              onOpenNote: _openNoteReader,
              onVaultMutated: _refreshNotes,
            )
          : Stack(
              children: [
                RefreshIndicator(
                  color: colors.accent,
                  backgroundColor: colors.surface,
                  onRefresh: _refreshNotes,
                  child: ListView(
                    padding: const EdgeInsets.only(top: 10, bottom: 88),
                    children: [
                      // 搜索栏
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: JiyueTextField(
                          colors: colors,
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          prefixIcon: 'search',
                          hintText: tr('Buscar título, ruta, texto o #etiqueta...', 'Search title, path, text, or #tag...'),
                          onChanged: _onSearchChanged,
                          suffix: _searchQuery.isNotEmpty
                              ? JiyueIconButton(
                                  colors: colors,
                                  icon: 'x',
                                  size: 28,
                                  iconSize: 14,
                                  tooltip: tr('Limpiar', 'Clear'),
                                  onPressed: () {
                                    _searchController.clear();
                                    _onSearchChanged('');
                                  },
                                )
                              : null,
                        ),
                      ),

                      // 动态标签与收藏筛选栏
                      if (filterChips.length > 1) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 30,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            children: filterChips.map((chip) {
                              final isSelected = activeFilter == chip;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: JiyueChoiceChip(
                                  colors: colors,
                                  label: chip == _kAllFilter
                                      ? tr('Todo', 'All')
                                      : (chip == _kBookmarkedFilter
                                          ? tr('Marcada', 'Bookmarked')
                                          : chip),
                                  icon: chip == _kBookmarkedFilter
                                      ? 'bookmark-filled'
                                      : null,
                                  selected: isSelected,
                                  onTap: () => setState(() => _selectedFilter = chip),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],

                      const SizedBox(height: 6),

                      // 今日速记 Hero 卡片
                      DailyHeroCard(
                        colors: colors,
                        onTapRecord: _openDailyQuickLog,
                      ),

                      // 列表小标题
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                        child: JiyueSectionHeader(
                          colors: colors,
                          title: tr('Notas (${filteredNotes.length})', 'Notes (${filteredNotes.length})'),
                          padding: EdgeInsets.zero,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_notes.isNotEmpty) ...[
                                JiyueIconButton(
                                  colors: colors,
                                  icon: 'bolt',
                                  size: 26,
                                  iconSize: 14,
                                  tooltip: tr('Nota aleatoria', 'Random note'),
                                  onPressed: _openRandomNote,
                                ),
                                const SizedBox(width: 6),
                              ],
                              JiyueBadge(
                                colors: colors,
                                label: activeProfile?.syncBadgeLabel ?? tr('Solo local', 'Local only'),
                                tone: hasRemoteSync
                                    ? JiyueBadgeTone.ok
                                    : JiyueBadgeTone.neutral,
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 笔记列表
                      if (filteredNotes.isEmpty)
                        JiyueEmptyState(
                          colors: colors,
                          icon: 'file-text',
                          title: _notes.isEmpty ? tr('Esta bóveda está vacía', 'This vault is empty') : tr('Sin notas coincidentes', 'No matching notes'),
                          subtitle: _notes.isEmpty
                              ? (hasRemoteSync
                                  ? tr('Pulsa Sincronizar o crea una nota nueva', 'Tap Sync to pull notes or create a new one')
                                  : tr('Pulsa el botón + para crear tu primera nota', 'Tap + to create your first note'))
                              : tr('Prueba otras palabras o filtros', 'Try different keywords or filters'),
                        )
                      else
                        ...filteredNotes.map((note) {
                          return NoteCard(
                            note: note,
                            colors: colors,
                            onTap: () => _openNoteReader(note.path),
                          );
                        }),
                    ],
                  ),
                ),

                // 右下角克制悬浮新建按钮
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: JiyueButton(
                    colors: colors,
                    label: tr('Nueva nota', 'New Note'),
                    icon: 'plus',
                    kind: JiyueButtonKind.primary,
                    size: JiyueControlSize.lg,
                    onPressed: _createNewNote,
                  ),
                ),
              ],
            ),
      bottomNavigationBar: JiyueBottomBar(
        currentIndex: _currentTab,
        colors: colors,
        onTabSelected: (idx) {
          if (idx == 0) {
            _searchFocusNode.unfocus();
            setState(() => _currentTab = 0);
          } else if (idx == 1) {
            _searchFocusNode.unfocus();
            setState(() => _currentTab = 1);
          } else if (idx == 2) {
            setState(() => _currentTab = 2);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _searchFocusNode.requestFocus();
            });
          } else if (idx == 3) {
            setState(() => _currentTab = 3);
            _openSettings();
          }
        },
      ),
    );
  }
}
