import '../services/i18n.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../bridge/vault_service.dart';
import '../models/exported_config.dart';
import '../services/platform_bridge.dart';
import '../theme/jiyue_theme.dart';
import '../views/qr_scan_page.dart';
import 'jiyue_controls.dart';
import 'vault_switcher_sheet.dart';

/// Shared user flows for creating, mounting, and importing vaults.
class VaultActions {
  static Future<bool> createLocalVaultFlow(
    BuildContext context, {
    required VaultService vaultService,
    required JiyueThemeColors colors,
  }) async {
    final ctrl = TextEditingController(text: tr('Mis notas', 'My Notes'));
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return JiyueDialog(
          colors: colors,
          icon: 'folder-plus',
          title: tr('Nueva bóveda local', 'New Local Vault'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              JiyueTextField(
                colors: colors,
                controller: ctrl,
                autofocus: true,
                label: tr('Nombre de la bóveda', 'Vault Name'),
                hintText: tr('ej. Personal, Trabajo...', 'e.g. Personal, Work...'),
                onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
              ),
              const SizedBox(height: 10),
              Text(
                tr('Crea una carpeta local vacía; podrás vincular Git, WebDAV o S3 después.', 'Creates an empty local folder; link Git, WebDAV, or S3 later.'),
                style: TextStyle(
                  fontSize: JiyueTokens.fontXs,
                  color: colors.textMuted,
                  height: 1.4,
                ),
              ),
            ],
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
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            ),
          ],
        );
      },
    );

    if (name == null || name.isEmpty) return false;
    await vaultService.createLocalVault(name);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Bóveda «$name» creada', 'Created vault "$name"'))),
      );
    }
    return true;
  }

  static Future<bool> openExternalFolderFlow(
    BuildContext context, {
    required VaultService vaultService,
    required JiyueThemeColors colors,
  }) async {
    final hasPerm = await PlatformBridge.hasStoragePermission();
    if (!hasPerm && context.mounted) {
      final grant = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          return JiyueDialog(
            colors: colors,
            icon: 'folder-open',
            title: tr('Permiso de almacenamiento requerido', 'Storage Permission Required'),
            content: Text(
              tr('Concede acceso a todos los archivos para abrir carpetas locales.', 'Grant all-files access to open local Markdown folders.'),
              style: TextStyle(
                fontSize: JiyueTokens.fontBase,
                color: colors.textSecondary,
                height: 1.45,
              ),
            ),
            actions: [
              JiyueButton(
                colors: colors,
                label: tr('Cancelar', 'Cancel'),
                kind: JiyueButtonKind.secondary,
                size: JiyueControlSize.sm,
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
              const SizedBox(width: 8),
              JiyueButton(
                colors: colors,
                label: tr('Conceder permiso', 'Grant Access'),
                icon: 'check',
                kind: JiyueButtonKind.primary,
                size: JiyueControlSize.sm,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          );
        },
      );
      if (grant != true) return false;
      final granted = await PlatformBridge.requestStoragePermission();
      if (!granted && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Permiso denegado; no se puede abrir la carpeta', 'Permission denied; cannot open folder'))),
        );
        return false;
      }
    }

    String? pickedPath;
    String? pickerError;
    try {
      pickedPath = await PlatformBridge.pickDirectory();
    } on PlatformException catch (e) {
      pickerError = e.message;
    } catch (e) {
      pickerError = e.toString();
    }

    if ((pickedPath == null || pickedPath.isEmpty) && context.mounted) {
      pickedPath = await _promptManualFolderPath(
        context,
        colors: colors,
        warningText: pickerError,
      );
    }

    if (pickedPath == null || pickedPath.trim().isEmpty) return false;
    final profile = await vaultService.openExternalVault(pickedPath.trim());
    final notes = await vaultService.listNotes();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Abierta «${profile.name}» (${notes.length} notas)', 'Opened "${profile.name}" (${notes.length} notes)')),
        ),
      );
    }
    return true;
  }

  static Future<String?> _promptManualFolderPath(
    BuildContext context, {
    required JiyueThemeColors colors,
    String? warningText,
  }) {
    final pathCtrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        return JiyueDialog(
          colors: colors,
          icon: 'folder-open',
          title: tr('Ruta de la carpeta de bóveda', 'Vault Folder Path'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (warningText != null && warningText.isNotEmpty) ...[
                JiyueBanner(
                  colors: colors,
                  tone: JiyueBadgeTone.warn,
                  message: warningText,
                ),
                const SizedBox(height: 10),
              ],
              JiyueTextField(
                colors: colors,
                controller: pathCtrl,
                autofocus: true,
                label: tr('Ruta absoluta', 'Absolute Path'),
                hintText: tr('ej. /storage/emulated/0/Documents/Obsidian', 'e.g. /storage/emulated/0/Documents/Obsidian'),
                onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
              ),
            ],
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
              label: tr('Abrir carpeta', 'Open Folder'),
              icon: 'check',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.sm,
              onPressed: () => Navigator.of(ctx).pop(pathCtrl.text.trim()),
            ),
          ],
        );
      },
    );
  }

  static Future<bool> importFromQrOrJsonFlow(
    BuildContext context, {
    required VaultService vaultService,
    required JiyueThemeColors colors,
    bool fromScanner = true,
    bool allowUpdateCurrent = false,
  }) async {
    String? rawPayload;
    if (fromScanner) {
      rawPayload = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => QrScanPage(colors: colors),
        ),
      );
    } else {
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      rawPayload = clip?.text?.trim();
      if ((rawPayload == null || rawPayload.isEmpty) && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('El portapapeles está vacío', 'Clipboard is empty'))),
        );
        return false;
      }
    }

    if (rawPayload == null || rawPayload.trim().isEmpty || !context.mounted) {
      return false;
    }

    ExportedConfig config;
    try {
      final json = jsonDecode(rawPayload.trim()) as Map<String, dynamic>;
      if (json['jiyue'] != 'config_export') {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(tr('No se reconoció código de configuración Opal', 'Unrecognized Opal config code'))),
          );
        }
        return false;
      }
      config = ExportedConfig.fromJson(json);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Error al analizar código: $e', 'Failed to parse config: $e'))),
        );
      }
      return false;
    }

    return showImportPreviewSheet(
      context,
      config: config,
      vaultService: vaultService,
      colors: colors,
      allowUpdateCurrent: allowUpdateCurrent && vaultService.hasActiveVault,
    );
  }

  static Future<bool> showImportPreviewSheet(
    BuildContext context, {
    required ExportedConfig config,
    required VaultService vaultService,
    required JiyueThemeColors colors,
    bool allowUpdateCurrent = false,
  }) async {
    final hasSync = config.s3 != null || config.webdav != null;
    final nameCtrl = TextEditingController(text: config.suggestedVaultName);
    var createNewVault = !allowUpdateCurrent;
    var pullNow = hasSync;
    var importing = false;

    final applied = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return JiyueModalSheet(
              colors: colors,
              icon: 'check',
              title: tr('Confirmar importación desde PC', 'Confirm Desktop Config Import'),
              subtitle:
                  hasSync ? tr('Incluye sincronización lista para conectar', 'Includes sync configuration ready to connect') : tr('Incluye servicios externos', 'Includes remote service settings'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasSync) ...[
                    if (allowUpdateCurrent) ...[
                      JiyueSegmented(
                        colors: colors,
                        fullWidth: true,
                        selectedIndex: createNewVault ? 0 : 1,
                        items: [
                          (tr('Nueva bóveda sincronizada', 'New Synced Vault'), 'folder-plus'),
                          (tr('Aplicar a actual', 'Apply to Current'), 'settings'),
                        ],
                        onChanged:
                            (i) =>
                                setSheetState(() => createNewVault = i == 0),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (createNewVault) ...[
                      JiyueTextField(
                        colors: colors,
                        controller: nameCtrl,
                        label: tr('Nombre de la nueva bóveda', 'New Vault Name'),
                        hintText: tr('Por defecto el mismo nombre que en PC', 'Defaults to desktop vault name'),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                  if (config.s3 != null) ...[
                    JiyueSectionHeader(
                      colors: colors,
                      title: tr('Configuración S3', 'S3 Storage Config'),
                      padding: const EdgeInsets.only(bottom: 6),
                    ),
                    JiyueSectionCard(
                      colors: colors,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('Bucket: ${config.s3!.bucket}', 'Bucket: ${config.s3!.bucket}'),
                            style: TextStyle(
                              fontSize: JiyueTokens.fontSm,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            tr('Endpoint: ${config.s3!.endpoint}', 'Endpoint: ${config.s3!.endpoint}'),
                            style: TextStyle(
                              fontSize: JiyueTokens.fontXs,
                              color: colors.textSecondary,
                            ),
                          ),
                          if (config.s3!.rootPrefix.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              tr('Prefijo: ${config.s3!.rootPrefix}', 'Prefix: ${config.s3!.rootPrefix}'),
                              style: TextStyle(
                                fontSize: JiyueTokens.fontXs,
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (config.webdav != null) ...[
                    JiyueSectionHeader(
                      colors: colors,
                      title: tr('Configuración WebDAV', 'WebDAV Sync Config'),
                      padding: const EdgeInsets.only(bottom: 6),
                    ),
                    JiyueSectionCard(
                      colors: colors,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('Endpoint: ${config.webdav!.endpoint}', 'Endpoint: ${config.webdav!.endpoint}'),
                            style: TextStyle(
                              fontSize: JiyueTokens.fontSm,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          if (config.webdav!.root.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              tr('Carpeta remota: ${config.webdav!.root}', 'Remote root: ${config.webdav!.root}'),
                              style: TextStyle(
                                fontSize: JiyueTokens.fontXs,
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (hasSync) ...[
                    JiyueSectionCard(
                      colors: colors,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: JiyueSwitchRow(
                        colors: colors,
                        title: tr('Sincronizar ahora al importar', 'Sync immediately after import'),
                        subtitle: tr('Descarga tus notas desde el servidor', 'Pull notes from remote server'),
                        value: pullNow,
                        onChanged: (v) => setSheetState(() => pullNow = v),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (config.ai != null) ...[
                    JiyueSectionHeader(
                      colors: colors,
                      title: tr('IA (${config.ai!.providers.length} proveedores)', 'AI (${config.ai!.providers.length} providers)'),
                      padding: const EdgeInsets.only(bottom: 6),
                    ),
                    JiyueSectionCard(
                      colors: colors,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children:
                            config.ai!.providers.map((p) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '${p.name} (${p.chatModel})',
                                  style: TextStyle(
                                    fontSize: JiyueTokens.fontSm,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              );
                            }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (config.memos != null) ...[
                    JiyueSectionHeader(
                      colors: colors,
                      title: tr('Configuración Memos', 'Memos Config'),
                      padding: const EdgeInsets.only(bottom: 6),
                    ),
                    JiyueSectionCard(
                      colors: colors,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('Endpoint: ${config.memos!.endpoint}', 'Endpoint: ${config.memos!.endpoint}'),
                            style: TextStyle(
                              fontSize: JiyueTokens.fontSm,
                              color: colors.textPrimary,
                            ),
                          ),
                          if (config.memos!.token.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              tr('Token incluido', 'Access token included'),
                              style: TextStyle(
                                fontSize: JiyueTokens.fontXs,
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: JiyueButton(
                          colors: colors,
                          label: tr('Cancelar', 'Cancel'),
                          kind: JiyueButtonKind.secondary,
                          expand: true,
                          onPressed:
                              importing ? null : () => Navigator.of(ctx).pop(false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: JiyueButton(
                          colors: colors,
                          label: importing ? tr('Aplicando...', 'Applying...') : tr('Importar', 'Import'),
                          icon: 'check',
                          loading: importing,
                          kind: JiyueButtonKind.primary,
                          expand: true,
                          onPressed:
                              importing
                                  ? null
                                  : () async {
                                    setSheetState(() => importing = true);
                                    if (config.ai != null) {
                                      await vaultService.saveAiConfig(
                                        config.ai!,
                                      );
                                    }
                                    if (config.memos != null) {
                                      await vaultService.saveMemosConfig(
                                        config.memos!,
                                      );
                                    }
                                    if (hasSync) {
                                      if (createNewVault) {
                                        await vaultService.importCloudVault(
                                          name: nameCtrl.text.trim(),
                                          s3: config.s3,
                                          webdav: config.webdav,
                                        );
                                      } else if (config.s3 != null) {
                                        await vaultService.saveS3Config(
                                          config.s3!,
                                        );
                                      } else if (config.webdav != null) {
                                        await vaultService.saveWebDavConfig(
                                          config.webdav!,
                                        );
                                      }
                                    }

                                    String syncFeedback = tr('Configuración importada', 'Desktop config imported');
                                    if (hasSync && pullNow) {
                                      final report =
                                          await vaultService.executeSync();
                                      syncFeedback =
                                          report.success
                                              ? report.message
                                              : tr('Configurada, pero falló la primera sincronización: ${report.message}', 'Configured, initial sync failed: ${report.message}');
                                    }

                                    if (ctx.mounted) {
                                      Navigator.of(ctx).pop(true);
                                    }
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text(syncFeedback),
                                            ),
                                          );
                                    }
                                  },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    return applied == true;
  }

  /// Displays a clean switcher & manager modal for all local/synced vaults.
  static Future<void> showVaultSwitcherSheet(
    BuildContext context, {
    required VaultService vaultService,
    required JiyueThemeColors colors,
  }) {
    return VaultSwitcherSheet.show(
      context,
      vaultService: vaultService,
      colors: colors,
    );
  }
}
