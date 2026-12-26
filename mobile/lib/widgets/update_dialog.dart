import '../services/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/update_service.dart';
import '../theme/jiyue_theme.dart';
import '../theme/theme_provider.dart';
import 'jiyue_controls.dart';

enum _UpdateStage {
  idle,
  downloading,
  readyToInstall,
  waitingPermission,
  error,
}

class UpdateDialog extends StatefulWidget {
  final UpdateCheckResult result;
  final ThemeProvider themeProvider;

  const UpdateDialog({
    super.key,
    required this.result,
    required this.themeProvider,
  });

  static Future<void> show(
    BuildContext context, {
    required UpdateCheckResult result,
    required ThemeProvider themeProvider,
  }) {
    return showDialog(
      context: context,
      builder: (_) =>
          UpdateDialog(result: result, themeProvider: themeProvider),
    );
  }

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  _UpdateStage _stage = _UpdateStage.idle;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _downloadedApkPath;
  String? _errorMessage;
  UpdateDownloadToken? _downloadToken;

  @override
  void dispose() {
    _downloadToken?.cancel();
    super.dispose();
  }

  Future<void> _startInAppDownload() async {
    final token = UpdateDownloadToken();
    setState(() {
      _downloadToken = token;
      _stage = _UpdateStage.downloading;
      _receivedBytes = 0;
      _totalBytes = widget.result.apkAsset?.size ?? 0;
      _errorMessage = null;
    });

    try {
      final file = await UpdateService.downloadApk(
        widget.result,
        cancelToken: token,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            if (total > 0) _totalBytes = total;
          });
        },
      );
      if (!mounted) return;
      _downloadedApkPath = file.path;
      await _triggerInstall(file.path);
    } on UpdateCancelledException {
      if (!mounted) return;
      setState(() {
        _stage = _UpdateStage.idle;
        _downloadToken = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _UpdateStage.error;
        _downloadToken = null;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _triggerInstall(String filePath) async {
    try {
      final installResult = await UpdateService.installApk(filePath);
      if (!mounted) return;
      setState(() {
        _stage = installResult == ApkInstallResult.permissionRequired
            ? _UpdateStage.waitingPermission
            : _UpdateStage.readyToInstall;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _UpdateStage.error;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _launchExternalBrowser() async {
    final url = widget.result.apkAsset?.downloadUrl ?? widget.result.releaseUrl;
    final uri = Uri.parse(url);
    try {
      final launched =
          await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        _copyUrlWithNotice(url);
      }
    } catch (_) {
      if (mounted) {
        _copyUrlWithNotice(url);
      }
    }
  }

  void _copyUrlWithNotice(String url) {
    Clipboard.setData(ClipboardData(text: url));
    setState(() {
      _errorMessage = tr('Enlace copiado al portapapeles', 'Download link copied to clipboard');
      if (_stage == _UpdateStage.idle) {
        _stage = _UpdateStage.error;
      }
    });
  }

  void _copyReleaseUrl() {
    Clipboard.setData(ClipboardData(text: widget.result.releaseUrl));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Enlace de GitHub copiado', 'GitHub release link copied'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.themeProvider.colors;
    final result = widget.result;

    if (!result.hasUpdate) {
      return JiyueDialog(
        colors: colors,
        icon: 'check',
        title: tr('Actualizado', 'Up to Date'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('Opal Mobile (v${result.currentVersion})', 'Opal Mobile (v${result.currentVersion})'),
              style: TextStyle(
                fontSize: JiyueTokens.fontMd,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tr('Ya tienes la versión más reciente.', 'You are on the latest version.'),
              style: TextStyle(
                fontSize: JiyueTokens.fontSm,
                color: colors.textMuted,
                height: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          JiyueButton(
            colors: colors,
            label: tr('Aceptar', 'OK'),
            kind: JiyueButtonKind.primary,
            size: JiyueControlSize.sm,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      );
    }

    final apk = result.apkAsset;
    final sizeStr = apk != null && apk.size > 0
        ? UpdateService.formatFileSize(apk.size)
        : null;
    final progressValue =
        _totalBytes > 0 ? (_receivedBytes / _totalBytes).clamp(0.0, 1.0) : null;
    final percentText = progressValue != null
        ? '${(progressValue * 100).round()}%'
        : tr('Descargando', 'Downloading');

    return PopScope(
      canPop: _stage != _UpdateStage.downloading,
      child: JiyueDialog(
        colors: colors,
        icon: 'sparkles',
        title: tr('Actualización disponible', 'Update Available'),
        badge: JiyueBadge(
          colors: colors,
          label: 'v${result.latestVersion}',
          tone: JiyueBadgeTone.accent,
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.52,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                JiyueSectionCard(
                  colors: colors,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        tr('Actual: v${result.currentVersion}', 'Current: v${result.currentVersion}'),
                        style: TextStyle(
                          fontSize: JiyueTokens.fontXs,
                          color: colors.textMuted,
                        ),
                      ),
                      if (sizeStr != null)
                        Text(
                          tr('Tamaño: $sizeStr', 'Package: $sizeStr'),
                          style: TextStyle(
                            fontSize: JiyueTokens.fontXs,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (_stage == _UpdateStage.downloading) ...[
                  const SizedBox(height: 10),
                  JiyueSectionCard(
                    colors: colors,
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _totalBytes > 0
                                  ? tr('Descargando (${UpdateService.formatFileSize(_receivedBytes)} / ${UpdateService.formatFileSize(_totalBytes)})', 'Downloading (${UpdateService.formatFileSize(_receivedBytes)} / ${UpdateService.formatFileSize(_totalBytes)})')
                                  : tr('Descargando (${UpdateService.formatFileSize(_receivedBytes)})', 'Downloading (${UpdateService.formatFileSize(_receivedBytes)})'),
                              style: TextStyle(
                                fontSize: JiyueTokens.fontXs,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                            Text(
                              percentText,
                              style: TextStyle(
                                fontSize: JiyueTokens.fontXs,
                                fontWeight: FontWeight.w600,
                                color: colors.accent,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius:
                              BorderRadius.circular(JiyueTokens.radiusPill),
                          child: LinearProgressIndicator(
                            value: progressValue,
                            minHeight: 6,
                            backgroundColor: colors.elevated,
                            color: colors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (_stage == _UpdateStage.waitingPermission) ...[
                  const SizedBox(height: 10),
                  JiyueBanner(
                    colors: colors,
                    tone: JiyueBadgeTone.warn,
                    icon: 'alert-triangle',
                    message:
                        tr('APK descargado. Habilita instalar apps desconocidas y pulsa Continuar.', 'APK downloaded. Allow unknown sources in settings, then tap Continue.'),
                  ),
                ] else if (_stage == _UpdateStage.readyToInstall) ...[
                  const SizedBox(height: 10),
                  JiyueBanner(
                    colors: colors,
                    tone: JiyueBadgeTone.ok,
                    icon: 'check',
                    message: tr('Instalador abierto. Si no aparece, pulsa Reinstalar.', 'Installer launched. Tap Reinstall if needed.'),
                  ),
                ] else if (_stage == _UpdateStage.error &&
                    _errorMessage != null) ...[
                  const SizedBox(height: 10),
                  JiyueBanner(
                    colors: colors,
                    tone: JiyueBadgeTone.danger,
                    icon: 'alert-triangle',
                    message: _errorMessage!,
                  ),
                ],
                const SizedBox(height: 12),
                JiyueSectionHeader(
                  colors: colors,
                  title: tr('Notas de versión', 'Changelog'),
                  padding: const EdgeInsets.only(bottom: 6),
                ),
                JiyueSectionCard(
                  colors: colors,
                  padding: const EdgeInsets.all(10),
                  child: result.releaseNotes.trim().isNotEmpty
                      ? MarkdownBody(
                          data: result.releaseNotes,
                          styleSheet: MarkdownStyleSheet.fromTheme(
                            Theme.of(context),
                          ).copyWith(
                            p: TextStyle(
                              fontSize: JiyueTokens.fontSm,
                              height: 1.5,
                              color: colors.textPrimary,
                            ),
                            h1: TextStyle(
                              fontSize: JiyueTokens.fontMd,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                            h2: TextStyle(
                              fontSize: JiyueTokens.fontBase,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                            h3: TextStyle(
                              fontSize: JiyueTokens.fontBase,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                            strong: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                            em: TextStyle(
                              fontStyle: FontStyle.italic,
                              color: colors.textSecondary,
                            ),
                            listBullet: TextStyle(
                              fontSize: JiyueTokens.fontSm,
                              color: colors.accent,
                            ),
                            code: TextStyle(
                              fontSize: JiyueTokens.fontXs,
                              color: colors.accent,
                              backgroundColor: colors.panel,
                              fontFamily: 'monospace',
                            ),
                            codeblockPadding: const EdgeInsets.all(8),
                            codeblockDecoration: BoxDecoration(
                              color: colors.panel,
                              borderRadius: BorderRadius.circular(
                                JiyueTokens.radiusMd,
                              ),
                              border: Border.all(
                                color: colors.borderSubtle,
                                width: 1,
                              ),
                            ),
                            blockquote: TextStyle(
                              fontSize: JiyueTokens.fontSm,
                              color: colors.textSecondary,
                            ),
                            blockquoteDecoration: BoxDecoration(
                              color: colors.panel,
                              border: Border(
                                left: BorderSide(
                                  color: colors.accent,
                                  width: 3,
                                ),
                              ),
                            ),
                            horizontalRuleDecoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: colors.borderSubtle,
                                  width: 1,
                                ),
                              ),
                            ),
                          ),
                        )
                      : Text(
                          tr('Mejoras de rendimiento y correcciones.', 'Performance improvements and bug fixes.'),
                          style: TextStyle(
                            fontSize: JiyueTokens.fontSm,
                            color: colors.textMuted,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
        actions: _buildActions(colors, apk, sizeStr),
      ),
    );
  }

  List<Widget> _buildActions(
    JiyueThemeColors colors,
    ReleaseAsset? apk,
    String? sizeStr,
  ) {
    switch (_stage) {
      case _UpdateStage.downloading:
        return [
          Expanded(
            child: JiyueButton(
              colors: colors,
              label: tr('Cancelar', 'Cancel'),
              icon: 'x',
              kind: JiyueButtonKind.secondary,
              size: JiyueControlSize.sm,
              expand: true,
              onPressed: () => _downloadToken?.cancel(),
            ),
          ),
        ];

      case _UpdateStage.waitingPermission:
        return [
          JiyueButton(
            colors: colors,
            label: tr('Permisos', 'Permissions'),
            kind: JiyueButtonKind.secondary,
            size: JiyueControlSize.sm,
            onPressed: () => UpdateService.openInstallPermissionSettings(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: JiyueButton(
              colors: colors,
              label: tr('Continuar', 'Continue'),
              icon: 'download',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.sm,
              expand: true,
              onPressed: _downloadedApkPath != null
                  ? () => _triggerInstall(_downloadedApkPath!)
                  : null,
            ),
          ),
        ];

      case _UpdateStage.readyToInstall:
        return [
          JiyueButton(
            colors: colors,
            label: tr('Cerrar', 'Close'),
            kind: JiyueButtonKind.secondary,
            size: JiyueControlSize.sm,
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: JiyueButton(
              colors: colors,
              label: tr('Reinstalar', 'Reinstall'),
              icon: 'download',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.sm,
              expand: true,
              onPressed: _downloadedApkPath != null
                  ? () => _triggerInstall(_downloadedApkPath!)
                  : null,
            ),
          ),
        ];

      case _UpdateStage.error:
        return [
          JiyueButton(
            colors: colors,
            label: tr('Navegador', 'Browser'),
            icon: 'link',
            kind: JiyueButtonKind.secondary,
            size: JiyueControlSize.sm,
            onPressed: _launchExternalBrowser,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: JiyueButton(
              colors: colors,
              label: apk != null ? tr('Reintentar', 'Retry') : tr('Ver lanzamiento', 'Open Release'),
              icon: 'refresh',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.sm,
              expand: true,
              onPressed: apk != null ? _startInAppDownload : _launchExternalBrowser,
            ),
          ),
        ];

      case _UpdateStage.idle:
        return [
          JiyueIconButton(
            colors: colors,
            icon: 'copy',
            tooltip: tr('Copiar enlace', 'Copy Link'),
            onPressed: _copyReleaseUrl,
          ),
          const SizedBox(width: 6),
          JiyueIconButton(
            colors: colors,
            icon: 'link',
            tooltip: tr('Abrir en navegador', 'Open in Browser'),
            onPressed: _launchExternalBrowser,
          ),
          const SizedBox(width: 8),
          JiyueButton(
            colors: colors,
            label: tr('Más tarde', 'Later'),
            kind: JiyueButtonKind.secondary,
            size: JiyueControlSize.sm,
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: JiyueButton(
              colors: colors,
              label: apk != null
                  ? (sizeStr != null ? tr('Actualizar ($sizeStr)', 'Update ($sizeStr)') : tr('Descargar', 'Download'))
                  : tr('Ir a GitHub', 'Releases'),
              icon: 'download',
              kind: JiyueButtonKind.primary,
              size: JiyueControlSize.sm,
              expand: true,
              onPressed: apk != null ? _startInAppDownload : _launchExternalBrowser,
            ),
          ),
        ];
    }
  }
}
