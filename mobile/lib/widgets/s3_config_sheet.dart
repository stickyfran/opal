import '../services/i18n.dart';
import 'package:flutter/material.dart';
import '../bridge/vault_service.dart';
import '../models/sync_config.dart';
import '../theme/jiyue_theme.dart';
import 'jiyue_controls.dart';

class S3ConfigSheet extends StatefulWidget {
  final VaultService vaultService;
  final JiyueThemeColors colors;

  const S3ConfigSheet({
    super.key,
    required this.vaultService,
    required this.colors,
  });

  static Future<void> show(
    BuildContext context, {
    required VaultService vaultService,
    required JiyueThemeColors colors,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => S3ConfigSheet(
        vaultService: vaultService,
        colors: colors,
      ),
    );
  }

  @override
  State<S3ConfigSheet> createState() => _S3ConfigSheetState();
}

class _S3ConfigSheetState extends State<S3ConfigSheet> {
  // 0 = S3, 1 = WebDAV
  late int _backendIndex;

  // S3 fields
  late final TextEditingController _endpointCtrl;
  late final TextEditingController _bucketCtrl;
  late final TextEditingController _regionCtrl;
  late final TextEditingController _accessKeyCtrl;
  late final TextEditingController _secretKeyCtrl;
  late final TextEditingController _prefixCtrl;
  late bool _forcePathStyle;

  // WebDAV fields
  late final TextEditingController _davEndpointCtrl;
  late final TextEditingController _davUserCtrl;
  late final TextEditingController _davPassCtrl;
  late final TextEditingController _davRootCtrl;

  bool _testing = false;
  JiyueBadgeTone? _testTone;
  String? _testMessage;

  @override
  void initState() {
    super.initState();
    final s3 = widget.vaultService.s3Config;
    final dav = widget.vaultService.webdavConfig;
    _backendIndex = (s3 == null && dav != null) ? 1 : 0;

    _endpointCtrl = TextEditingController(text: s3?.endpoint ?? '');
    _bucketCtrl = TextEditingController(text: s3?.bucket ?? '');
    _regionCtrl = TextEditingController(text: s3?.region ?? 'us-east-1');
    _accessKeyCtrl = TextEditingController(text: s3?.accessKeyId ?? '');
    _secretKeyCtrl = TextEditingController(text: s3?.secretAccessKey ?? '');
    _prefixCtrl = TextEditingController(
      text: s3?.rootPrefix ?? 'jiyue/${widget.vaultService.vaultName}/',
    );
    _forcePathStyle = s3?.forcePathStyle ?? true;

    _davEndpointCtrl = TextEditingController(text: dav?.endpoint ?? '');
    _davUserCtrl = TextEditingController(text: dav?.username ?? '');
    _davPassCtrl = TextEditingController(text: dav?.password ?? '');
    _davRootCtrl = TextEditingController(
      text: dav?.root ?? 'jiyue/${widget.vaultService.vaultName}/',
    );
  }

  @override
  void dispose() {
    _endpointCtrl.dispose();
    _bucketCtrl.dispose();
    _regionCtrl.dispose();
    _accessKeyCtrl.dispose();
    _secretKeyCtrl.dispose();
    _prefixCtrl.dispose();
    _davEndpointCtrl.dispose();
    _davUserCtrl.dispose();
    _davPassCtrl.dispose();
    _davRootCtrl.dispose();
    super.dispose();
  }

  S3Config? _buildS3Config() {
    final endpoint = _endpointCtrl.text.trim();
    final bucket = _bucketCtrl.text.trim();
    if (endpoint.isEmpty || bucket.isEmpty) return null;
    return S3Config(
      endpoint: endpoint,
      region: _regionCtrl.text.trim().isEmpty
          ? 'us-east-1'
          : _regionCtrl.text.trim(),
      bucket: bucket,
      accessKeyId: _accessKeyCtrl.text.trim(),
      secretAccessKey: _secretKeyCtrl.text.trim(),
      rootPrefix: _prefixCtrl.text.trim(),
      forcePathStyle: _forcePathStyle,
    );
  }

  WebDavConfig? _buildWebDavConfig() {
    final endpoint = _davEndpointCtrl.text.trim();
    if (endpoint.isEmpty) return null;
    return WebDavConfig(
      endpoint: endpoint,
      username: _davUserCtrl.text.trim(),
      password: _davPassCtrl.text,
      root: _davRootCtrl.text.trim(),
    );
  }

  Future<void> _testConnection() async {
    final Map<String, dynamic>? storeJson;
    if (_backendIndex == 0) {
      storeJson = _buildS3Config()?.toJson();
      if (storeJson == null) {
        setState(() {
          _testTone = JiyueBadgeTone.warn;
          _testMessage = tr('Introduce endpoint y bucket S3', 'Enter S3 endpoint and bucket');
        });
        return;
      }
    } else {
      storeJson = _buildWebDavConfig()?.toJson();
      if (storeJson == null) {
        setState(() {
          _testTone = JiyueBadgeTone.warn;
          _testMessage = tr('Introduce la URL de WebDAV', 'Enter WebDAV URL');
        });
        return;
      }
    }

    setState(() {
      _testing = true;
      _testTone = JiyueBadgeTone.neutral;
      _testMessage = tr('Probando conexión y permisos...', 'Testing connectivity & permissions...');
    });

    final result = await widget.vaultService.testSyncConnection(storeJson);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testTone = result.success ? JiyueBadgeTone.ok : JiyueBadgeTone.danger;
      _testMessage = result.message.isNotEmpty
          ? result.message
          : (result.success ? tr('Conexión OK (lectura y escritura)', 'Connection OK (read/write)') : tr('Error de conexión', 'Connection failed'));
    });
  }

  Future<void> _saveConfig() async {
    if (_backendIndex == 0) {
      final cfg = _buildS3Config();
      if (cfg == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Endpoint y bucket obligatorios', 'S3 endpoint and bucket required'))),
        );
        return;
      }
      await widget.vaultService.saveS3Config(cfg);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Sincronización S3 guardada', 'S3 sync config saved'))),
        );
        Navigator.of(context).pop();
      }
    } else {
      final cfg = _buildWebDavConfig();
      if (cfg == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('URL WebDAV obligatoria', 'WebDAV endpoint required'))),
        );
        return;
      }
      await widget.vaultService.saveWebDavConfig(cfg);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Sincronización WebDAV guardada', 'WebDAV sync config saved'))),
        );
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _unbindSync() async {
    await widget.vaultService.clearSyncConfig();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Sincronización desvinculada (solo local)', 'Sync disconnected (local only)'))),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final hasRemoteSync = widget.vaultService.activeVault?.hasRemoteSync ?? false;

    return JiyueModalSheet(
      colors: colors,
      icon: 'link',
      title: tr('Ajustes de sincronización', 'Vault Sync Settings'),
      subtitle: tr('Bóveda: ${widget.vaultService.vaultName}', 'Vault: ${widget.vaultService.vaultName}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          JiyueSegmented(
            colors: colors,
            fullWidth: true,
            selectedIndex: _backendIndex,
            items: [
              (tr('Almacenamiento S3', 'S3 Storage'), 'link'),
              ('WebDAV', 'folder'),
            ],
            onChanged: (idx) {
              setState(() {
                _backendIndex = idx;
                _testTone = null;
                _testMessage = null;
              });
            },
          ),
          const SizedBox(height: 14),

          if (_backendIndex == 0) ...[
            JiyueTextField(
              colors: colors,
              controller: _endpointCtrl,
              label: tr('Endpoint S3', 'S3 Endpoint URL'),
              hintText: tr('ej. https://s3.amazonaws.com', 'e.g. https://s3.amazonaws.com'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: JiyueTextField(
                    colors: colors,
                    controller: _bucketCtrl,
                    label: tr('Bucket', 'Bucket'),
                    hintText: tr('ej. opal', 'e.g. opal'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 1,
                  child: JiyueTextField(
                    colors: colors,
                    controller: _regionCtrl,
                    label: tr('Región', 'Region'),
                    hintText: 'us-east-1',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            JiyueTextField(
              colors: colors,
              controller: _accessKeyCtrl,
              label: 'Access Key ID',
              hintText: tr('Access Key ID', 'Access Key ID'),
            ),
            const SizedBox(height: 12),
            JiyueTextField(
              colors: colors,
              controller: _secretKeyCtrl,
              obscureText: true,
              label: 'Secret Access Key',
              hintText: tr('Secret Access Key', 'Secret Access Key'),
            ),
            const SizedBox(height: 12),
            JiyueTextField(
              colors: colors,
              controller: _prefixCtrl,
              label: tr('Prefijo de ruta', 'Root Prefix'),
              hintText: tr('ej. opal/MyNotes/', 'e.g. opal/MyNotes/'),
            ),
            const SizedBox(height: 12),
            JiyueSectionCard(
              colors: colors,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: JiyueSwitchRow(
                colors: colors,
                title: tr('Modo Path-Style', 'Path-Style Addressing'),
                subtitle: tr('Para MinIO, RustFS y S3 propios', 'For MinIO, RustFS & self-hosted S3'),
                value: _forcePathStyle,
                onChanged: (v) => setState(() => _forcePathStyle = v),
              ),
            ),
          ] else ...[
            JiyueTextField(
              colors: colors,
              controller: _davEndpointCtrl,
              label: tr('URL del servidor WebDAV', 'WebDAV Endpoint URL'),
              hintText: tr('ej. https://dav.example.com/dav/', 'e.g. https://dav.example.com/dav/'),
            ),
            const SizedBox(height: 12),
            JiyueTextField(
              colors: colors,
              controller: _davUserCtrl,
              label: tr('Usuario', 'Username'),
              hintText: tr('Usuario WebDAV', 'WebDAV username'),
            ),
            const SizedBox(height: 12),
            JiyueTextField(
              colors: colors,
              controller: _davPassCtrl,
              obscureText: true,
              label: tr('Contraseña / Token', 'Password / Token'),
              hintText: tr('Contraseña WebDAV', 'WebDAV password'),
            ),
            const SizedBox(height: 12),
            JiyueTextField(
              colors: colors,
              controller: _davRootCtrl,
              label: tr('Carpeta remota', 'Remote Root'),
              hintText: tr('ej. opal/MyNotes/', 'e.g. opal/MyNotes/'),
            ),
          ],

          const SizedBox(height: 12),
          if (_testMessage != null && _testTone != null) ...[
            JiyueBanner(
              colors: colors,
              tone: _testTone!,
              message: _testMessage!,
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: JiyueButton(
                  colors: colors,
                  label: _testing ? tr('Probando...', 'Testing...') : tr('Probar conexión', 'Test Connection'),
                  icon: 'bolt',
                  loading: _testing,
                  kind: JiyueButtonKind.secondary,
                  expand: true,
                  onPressed: _testing ? null : _testConnection,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: JiyueButton(
                  colors: colors,
                  label: tr('Guardar', 'Save'),
                  icon: 'check',
                  kind: JiyueButtonKind.primary,
                  expand: true,
                  onPressed: _saveConfig,
                ),
              ),
            ],
          ),
          if (hasRemoteSync) ...[
            const SizedBox(height: 10),
            JiyueButton(
              colors: colors,
              label: tr('Desvincular sincronización', 'Disconnect sync (keep local notes)'),
              icon: 'trash',
              kind: JiyueButtonKind.danger,
              size: JiyueControlSize.sm,
              expand: true,
              onPressed: _unbindSync,
            ),
          ],
        ],
      ),
    );
  }
}
