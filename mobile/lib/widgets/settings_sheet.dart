import '../services/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../bridge/vault_service.dart';
import '../services/update_service.dart';
import '../theme/jiyue_theme.dart';
import '../theme/theme_provider.dart';
import '../views/flashcards_page.dart';
import '../views/insights_page.dart';
import '../views/trash_page.dart';
import 'ai_config_sheet.dart';
import 'jiyue_controls.dart';
import 'jiyue_icon.dart';
import 'memos_config_sheet.dart';
import 'remote_wizard_sheet.dart';
import 's3_config_sheet.dart';
import 'update_dialog.dart';
import 'vault_actions.dart';
import 'vault_switcher_sheet.dart';

class SettingsModalSheet extends StatefulWidget {
  final ThemeProvider themeProvider;
  final VaultService vaultService;
  final int noteCount;

  const SettingsModalSheet({
    super.key,
    required this.themeProvider,
    required this.vaultService,
    required this.noteCount,
  });

  @override
  State<SettingsModalSheet> createState() => _SettingsModalSheetState();
}

class _SettingsModalSheetState extends State<SettingsModalSheet> {
  bool _checkingUpdate = false;
  String _installedVersion = currentAppVersion;
  String? _updateMessage;
  bool _updateIsError = false;

  @override
  void initState() {
    super.initState();
    _loadInstalledVersion();
  }

  Future<void> _loadInstalledVersion() async {
    final version = await UpdateService.getInstalledVersion();
    if (mounted && version != _installedVersion) {
      setState(() => _installedVersion = version);
    }
  }

  Future<void> _openReleasesPage() async {
    final uri = Uri.parse(
      'https://github.com/$defaultRepoOwner/$defaultRepoName/releases/latest',
    );
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        Clipboard.setData(ClipboardData(text: uri.toString()));
        setState(() {
          _updateMessage = tr('Enlace copiado al portapapeles', 'Release link copied to clipboard');
          _updateIsError = false;
        });
      }
    } catch (_) {
      if (mounted) {
        Clipboard.setData(ClipboardData(text: uri.toString()));
        setState(() {
          _updateMessage = tr('Enlace copiado al portapapeles', 'Release link copied to clipboard');
          _updateIsError = false;
        });
      }
    }
  }

  Future<void> _checkUpdate() async {
    setState(() {
      _checkingUpdate = true;
      _updateMessage = null;
      _updateIsError = false;
    });
    try {
      final res =
          await UpdateService.checkUpdate(currentVersion: _installedVersion);
      if (!mounted) return;
      setState(() => _checkingUpdate = false);
      if (!res.hasUpdate) {
        setState(() {
          _updateMessage = tr('Ya tienes la última versión v${res.currentVersion}', 'Up to date: v${res.currentVersion}');
          _updateIsError = false;
        });
        return;
      }
      UpdateDialog.show(
        context,
        result: res,
        themeProvider: widget.themeProvider,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _checkingUpdate = false;
        _updateMessage = tr('Error al buscar actualizaciones: $msg', 'Update check failed: $msg');
        _updateIsError = true;
      });
    }
  }

  String _syncSummaryText() {
    final parts = <String>[];
    if (widget.vaultService.s3Config != null) {
      parts.add('S3 (${widget.vaultService.s3Config!.bucket})');
    } else if (widget.vaultService.webdavConfig != null) {
      parts.add('WebDAV');
    }
    if (widget.vaultService.aiConfig != null) {
      parts.add(tr('IA (${widget.vaultService.aiConfig!.providers.length})', 'AI (${widget.vaultService.aiConfig!.providers.length} providers)'));
    }
    if (widget.vaultService.memosConfig != null) {
      parts.add(tr('Memos (conectado)', 'Memos (connected)'));
    }
    return parts.isEmpty ? tr('Configuración importada', 'Config imported') : '${tr('Configurado', 'Configured')}: ${parts.join(' · ')}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.themeProvider.colors;
    final aiConfig = widget.vaultService.aiConfig;
    final activeProvider =
        (aiConfig != null && aiConfig.providers.isNotEmpty)
            ? aiConfig.providers.firstWhere(
                (p) => p.id == aiConfig.activeChat,
                orElse: () => aiConfig.providers.first,
              )
            : null;
    final activeVault = widget.vaultService.activeVault;
    final s3Config = widget.vaultService.s3Config;
    final davConfig = widget.vaultService.webdavConfig;
    final memosConfig = widget.vaultService.memosConfig;

    return JiyueModalSheet(
      colors: colors,
      icon: 'settings',
      title: tr('Apariencia y bóvedas', 'Appearance & Vaults'),
      subtitle: tr('Mismos temas y configuración que Opal escritorio', 'Shared themes & vault settings with desktop'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 一、主题外观切换
          JiyueSectionHeader(
            colors: colors,
            title: tr('Tema', 'Theme'),
          ),
          ...JiyueThemeColors.allThemes.map((theme) {
            final isSelected = theme.id == widget.themeProvider.themeId;
            return JiyueSectionCard(
              colors: colors,
              active: isSelected,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              onTap: () {
                widget.themeProvider.setTheme(theme.id);
                setState(() {});
              },
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 32,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: theme.canvas,
                      borderRadius: BorderRadius.circular(JiyueTokens.radiusSm),
                      border: Border.all(color: theme.border, width: 1),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: double.infinity,
                          decoration: BoxDecoration(
                            color: theme.accent,
                            borderRadius: BorderRadius.circular(
                              JiyueTokens.radiusPill,
                            ),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: theme.surface,
                              borderRadius: BorderRadius.circular(
                                JiyueTokens.radiusSm,
                              ),
                              border: Border.all(
                                color: theme.borderSubtle,
                                width: 1,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          theme.name,
                          style: TextStyle(
                            fontSize: JiyueTokens.fontBase,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          theme.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: JiyueTokens.fontXs,
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isSelected) ...[
                    const SizedBox(width: 8),
                    JiyueBadge(
                      colors: colors,
                      label: tr('Activo', 'Active'),
                      tone: JiyueBadgeTone.accent,
                      icon: 'check',
                    ),
                  ],
                ],
              ),
            );
          }),

          // Accent color swatches (matching desktop PRESET_ACCENTS)
          const SizedBox(height: 8),
          JiyueSectionHeader(
            colors: colors,
            title: tr('Color de acento', 'Accent Color'),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              JiyueChoiceChip(
                colors: colors,
                label: tr('Tema', 'Theme'),
                selected: widget.themeProvider.accentIdx == null,
                onTap: () {
                  widget.themeProvider.setAccentIndex(null);
                  setState(() {});
                },
              ),
              ...List.generate(JiyueThemeColors.presetAccents.length, (idx) {
                final (name, swatch) = JiyueThemeColors.presetAccents[idx];
                final active = widget.themeProvider.accentIdx == idx;
                return InkWell(
                  onTap: () {
                    widget.themeProvider.setAccentIndex(idx);
                    setState(() {});
                  },
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: active ? swatch.withAlpha(42) : colors.elevated,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: active ? swatch : colors.border,
                        width: active ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: swatch, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          name,
                          style: TextStyle(fontSize: 11, color: colors.textPrimary),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),

          const SizedBox(height: 16),

          // Language selector
          JiyueSectionHeader(
            colors: colors,
            title: tr('Idioma', 'Language'),
          ),
          JiyueSectionCard(
            colors: colors,
            child: JiyueSegmented(
              colors: colors,
              fullWidth: true,
              items: [
                (tr('Auto / Sistema', 'Auto / System'), null),
                ('Español', null),
                ('English', null),
              ],
              selectedIndex: switch (OpalI18n.instance.configured) {
                'es' => 1,
                'en' => 2,
                _ => 0,
              },
              onChanged: (idx) async {
                final mode = switch (idx) {
                  1 => 'es',
                  2 => 'en',
                  _ => 'auto',
                };
                await OpalI18n.instance.setLocale(mode);
                if (mounted) setState(() {});
              },
            ),
          ),

          const SizedBox(height: 16),

          // 二、当前笔记库（多库管理入口）
          JiyueSectionHeader(
            colors: colors,
            title: tr('Bóvedas (${widget.vaultService.vaults.length})', 'Vaults (${widget.vaultService.vaults.length})'),
          ),
          JiyueSectionCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    JiyueIcon('folder', color: colors.accent, size: 17),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.vaultService.vaultName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: JiyueTokens.fontMd,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    JiyueBadge(
                      colors: colors,
                      label: activeVault != null
                          ? tr('${activeVault.syncBadgeLabel} · ${widget.noteCount} notas', '${activeVault.syncBadgeLabel} · ${widget.noteCount} notes')
                          : tr('Sin abrir', 'Closed'),
                      tone: (activeVault?.hasRemoteSync ?? false)
                          ? JiyueBadgeTone.ok
                          : JiyueBadgeTone.neutral,
                    ),
                  ],
                ),
                if (widget.vaultService.vaultPath.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    widget.vaultService.vaultPath,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: JiyueTokens.fontXs,
                      color: colors.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: JiyueButton(
                        colors: colors,
                        label: tr('Cambiar / gestionar', 'Switch / Manage'),
                        icon: 'selector',
                        kind: JiyueButtonKind.primary,
                        size: JiyueControlSize.xs,
                        expand: true,
                        onPressed: () async {
                          await VaultSwitcherSheet.show(
                            context,
                            vaultService: widget.vaultService,
                            colors: colors,
                          );
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
                    if (widget.vaultService.vaultPath.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      JiyueButton(
                        colors: colors,
                        label: tr('Copiar ruta', 'Copy path'),
                        icon: 'copy',
                        kind: JiyueButtonKind.secondary,
                        size: JiyueControlSize.xs,
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: widget.vaultService.vaultPath),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(tr('Ruta copiada', 'Vault path copied'))),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 三、跨端快捷配置导入
          JiyueSectionHeader(
            colors: colors,
            title: tr('Importar desde PC', 'Import from PC'),
            trailing: JiyueBadge(
              colors: colors,
              label: tr('Rápido', 'Quick setup'),
              tone: JiyueBadgeTone.accent,
            ),
          ),
          JiyueSectionCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Escanea el QR de Opal escritorio para importar S3, WebDAV, Memos e IA.', 'Scan the QR in Opal desktop to import S3, WebDAV, Memos, and AI.'),
                  style: TextStyle(
                    fontSize: JiyueTokens.fontSm,
                    color: colors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: JiyueButton(
                        colors: colors,
                        label: tr('Escanear QR', 'Scan QR'),
                        icon: 'qrcode',
                        kind: JiyueButtonKind.primary,
                        size: JiyueControlSize.sm,
                        expand: true,
                        onPressed: () async {
                          final ok = await VaultActions.importFromQrOrJsonFlow(
                            context,
                            vaultService: widget.vaultService,
                            colors: colors,
                            fromScanner: true,
                            allowUpdateCurrent: true,
                          );
                          if (ok && mounted) setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: JiyueButton(
                        colors: colors,
                        label: tr('Pegar código', 'Paste code'),
                        icon: 'copy',
                        kind: JiyueButtonKind.secondary,
                        size: JiyueControlSize.sm,
                        expand: true,
                        onPressed: () async {
                          final ok = await VaultActions.importFromQrOrJsonFlow(
                            context,
                            vaultService: widget.vaultService,
                            colors: colors,
                            fromScanner: false,
                            allowUpdateCurrent: true,
                          );
                          if (ok && mounted) setState(() {});
                        },
                      ),
                    ),
                  ],
                ),
                if (s3Config != null ||
                    davConfig != null ||
                    aiConfig != null ||
                    memosConfig != null) ...[
                  JiyueDivider(
                    colors: colors,
                    margin: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  JiyueBanner(
                    colors: colors,
                    tone: JiyueBadgeTone.ok,
                    icon: 'check',
                    message: _syncSummaryText(),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 四、AI 助手
          JiyueSectionHeader(
            colors: colors,
            title: tr('Asistente IA', 'AI Assistant'),
          ),
          JiyueSectionCard(
            colors: colors,
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(JiyueTokens.radiusSm),
                  ),
                  child: JiyueIcon('sparkles', color: colors.accent, size: 17),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeProvider != null
                            ? tr('Proveedor: ${activeProvider.name}', 'Provider: ${activeProvider.name}')
                            : tr('Sin proveedor IA', 'No AI provider'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: JiyueTokens.fontBase,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        activeProvider != null
                            ? tr('Modelo: ${activeProvider.chatModel}', 'Model: ${activeProvider.chatModel}')
                            : tr('Toca para añadir OpenAI o Anthropic', 'Tap to add OpenAI or Anthropic'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: JiyueTokens.fontXs,
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                JiyueButton(
                  colors: colors,
                  label: activeProvider != null ? tr('Gestionar', 'Manage') : tr('Configurar', 'Configure'),
                  kind: JiyueButtonKind.secondary,
                  size: JiyueControlSize.sm,
                  onPressed: () async {
                    await AiConfigSheet.show(
                      context,
                      vaultService: widget.vaultService,
                      colors: colors,
                    );
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 五、当前库云端同步
          JiyueSectionHeader(
            colors: colors,
            title: tr('Sincronización en la nube', 'Cloud Sync'),
          ),
          JiyueSectionCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.accentSoft,
                        borderRadius: BorderRadius.circular(JiyueTokens.radiusSm),
                      ),
                      child: JiyueIcon('link', color: colors.accent, size: 17),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s3Config != null
                                ? tr('Bucket S3: ${s3Config.bucket}', 'S3 Bucket: ${s3Config.bucket}')
                                : (davConfig != null
                                    ? 'WebDAV: ${davConfig.endpoint}'
                                    : tr('Solo local', 'Local only')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: JiyueTokens.fontBase,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            s3Config != null
                                ? '${tr('Prefijo', 'Prefix')}: ${s3Config.rootPrefix.isEmpty ? tr('(raíz del bucket)', '(bucket root)') : s3Config.rootPrefix}'
                                : (davConfig != null
                                    ? '${tr('Carpeta remota', 'Remote root')}: ${davConfig.root.isEmpty ? '/' : davConfig.root}'
                                    : tr('Vincula Git, WebDAV o S3 cuando quieras', 'Connect Git, WebDAV, or S3 anytime')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: JiyueTokens.fontXs,
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    JiyueButton(
                      colors: colors,
                      label: (s3Config != null || davConfig != null) ? tr('Gestionar', 'Manage') : tr('Configurar', 'Configure'),
                      kind: JiyueButtonKind.secondary,
                      size: JiyueControlSize.sm,
                      onPressed: widget.vaultService.hasActiveVault
                          ? () async {
                              await S3ConfigSheet.show(
                                context,
                                vaultService: widget.vaultService,
                                colors: colors,
                              );
                              if (mounted) setState(() {});
                            }
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                JiyueButton(
                  colors: colors,
                  label: tr('Asistente Git / WebDAV', 'Git / WebDAV Wizard'),
                  icon: 'download',
                  kind: JiyueButtonKind.secondary,
                  size: JiyueControlSize.sm,
                  expand: true,
                  onPressed: () async {
                    await RemoteWizardSheet.show(
                      context,
                      vaultService: widget.vaultService,
                      colors: colors,
                      initialMode: widget.vaultService.hasActiveVault
                          ? RemoteWizardMode.linkAndSync
                          : RemoteWizardMode.newVault,
                    );
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 六、Memos 速记
          JiyueSectionHeader(
            colors: colors,
            title: tr('Memos', 'Memos'),
          ),
          JiyueSectionCard(
            colors: colors,
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(JiyueTokens.radiusSm),
                  ),
                  child: JiyueIcon('calendar', color: colors.accent, size: 17),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        memosConfig != null
                            ? tr('URL: ${memosConfig.endpoint}', 'Endpoint: ${memosConfig.endpoint}')
                            : tr('Memos no configurado', 'Memos not configured'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: JiyueTokens.fontBase,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        memosConfig != null
                            ? tr('Token guardado; toca para probar o editar', 'Token saved; tap to test or edit')
                            : tr('Toca para vincular tu servidor Memos', 'Tap to connect your Memos server'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: JiyueTokens.fontXs,
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                JiyueButton(
                  colors: colors,
                  label: memosConfig != null ? tr('Gestionar', 'Manage') : tr('Configurar', 'Configure'),
                  kind: JiyueButtonKind.secondary,
                  size: JiyueControlSize.sm,
                  onPressed: () async {
                    await MemosConfigSheet.show(
                      context,
                      vaultService: widget.vaultService,
                      colors: colors,
                    );
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Noteriv Tools (Insights, Flashcards, Trash)
          JiyueSectionHeader(
            colors: colors,
            title: tr('Herramientas', 'Tools'),
          ),
          JiyueSectionCard(
            colors: colors,
            child: Row(
              children: [
                Expanded(
                  child: JiyueButton(
                    colors: colors,
                    label: tr('Estadísticas', 'Insights'),
                    icon: 'affiliate',
                    kind: JiyueButtonKind.secondary,
                    size: JiyueControlSize.xs,
                    expand: true,
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => InsightsPage(
                            vaultService: widget.vaultService,
                            colors: colors,
                            themeProvider: widget.themeProvider,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: JiyueButton(
                    colors: colors,
                    label: tr('Tarjetas', 'Flashcards'),
                    icon: 'sparkles',
                    kind: JiyueButtonKind.secondary,
                    size: JiyueControlSize.xs,
                    expand: true,
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => FlashcardsPage(
                            vaultService: widget.vaultService,
                            colors: colors,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: JiyueButton(
                    colors: colors,
                    label: tr('Papelera', 'Trash'),
                    icon: 'trash',
                    kind: JiyueButtonKind.secondary,
                    size: JiyueControlSize.xs,
                    expand: true,
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => TrashPage(
                            vaultService: widget.vaultService,
                            colors: colors,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 七、版本与更新
          JiyueSectionHeader(
            colors: colors,
            title: kIsFossBuild ? tr('Acerca de', 'About') : tr('Versión y actualizaciones', 'Version & Updates'),
          ),
          JiyueSectionCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.accentSoft,
                        borderRadius: BorderRadius.circular(
                          JiyueTokens.radiusSm,
                        ),
                      ),
                      child: JiyueIcon(
                        kIsFossBuild ? 'info-circle' : 'download',
                        color: colors.accent,
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('Opal Mobile', 'Opal Mobile'),
                            style: TextStyle(
                              fontSize: JiyueTokens.fontBase,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            kIsFossBuild
                                ? tr('Versión: v$_installedVersion (FOSS)', 'Version: v$_installedVersion (FOSS)')
                                : tr('Versión: v$_installedVersion', 'Version: v$_installedVersion'),
                            style: TextStyle(
                              fontSize: JiyueTokens.fontXs,
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (kIsFossBuild)
                      JiyueButton(
                        colors: colors,
                        label: tr('Lanzamientos', 'Releases'),
                        icon: 'link',
                        kind: JiyueButtonKind.secondary,
                        size: JiyueControlSize.sm,
                        onPressed: _openReleasesPage,
                      )
                    else
                      JiyueButton(
                        colors: colors,
                        label: _checkingUpdate ? tr('Buscando...', 'Checking...') : tr('Buscar actualización', 'Check Update'),
                        icon: 'refresh',
                        loading: _checkingUpdate,
                        kind: JiyueButtonKind.primary,
                        size: JiyueControlSize.sm,
                        onPressed: _checkingUpdate ? null : _checkUpdate,
                      ),
                  ],
                ),
                if (_updateMessage != null) ...[
                  JiyueDivider(
                    colors: colors,
                    margin: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  JiyueBanner(
                    colors: colors,
                    tone: _updateIsError
                        ? JiyueBadgeTone.danger
                        : JiyueBadgeTone.ok,
                    icon: _updateIsError ? 'alert-triangle' : 'check',
                    message: _updateMessage!,
                  ),
                  if (_updateIsError) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: JiyueButton(
                        colors: colors,
                        label: tr('Abrir web', 'Open Web'),
                        icon: 'link',
                        kind: JiyueButtonKind.secondary,
                        size: JiyueControlSize.xs,
                        onPressed: _openReleasesPage,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
