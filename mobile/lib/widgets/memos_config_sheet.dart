import '../services/i18n.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import '../bridge/vault_service.dart';
import '../models/exported_config.dart';
import '../theme/jiyue_theme.dart';
import 'jiyue_controls.dart';

class MemosConfigSheet extends StatefulWidget {
  final VaultService vaultService;
  final JiyueThemeColors colors;

  const MemosConfigSheet({
    super.key,
    required this.vaultService,
    required this.colors,
  });

  static Future<void> show(
    BuildContext context, {
    required VaultService vaultService,
    required JiyueThemeColors colors,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MemosConfigSheet(
        vaultService: vaultService,
        colors: colors,
      ),
    );
  }

  @override
  State<MemosConfigSheet> createState() => _MemosConfigSheetState();
}

class _MemosConfigSheetState extends State<MemosConfigSheet> {
  late final TextEditingController _endpointCtrl;
  late final TextEditingController _tokenCtrl;

  bool _testing = false;
  JiyueBadgeTone? _testTone;
  String? _testMessage;

  @override
  void initState() {
    super.initState();
    final cfg = widget.vaultService.memosConfig;
    _endpointCtrl = TextEditingController(text: cfg?.endpoint ?? '');
    _tokenCtrl = TextEditingController(text: cfg?.token ?? '');
  }

  @override
  void dispose() {
    _endpointCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _testMemosConnection() async {
    final endpoint = _endpointCtrl.text.trim().replaceAll(RegExp(r'/+$'), '');
    final token = _tokenCtrl.text.trim();
    if (endpoint.isEmpty) {
      setState(() {
        _testTone = JiyueBadgeTone.warn;
        _testMessage = tr('Introduce la URL de Memos', 'Enter Memos URL');
      });
      return;
    }

    setState(() {
      _testing = true;
      _testTone = JiyueBadgeTone.neutral;
      _testMessage = tr('Conectando con Memos...', 'Connecting to Memos...');
    });

    final stopwatch = Stopwatch()..start();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final uri = Uri.parse('$endpoint/api/v1/ping');
      final req = await client.getUrl(uri);
      if (token.isNotEmpty) {
        req.headers.set('Authorization', 'Bearer $token');
      }
      final resp = await req.close();
      stopwatch.stop();

      if (mounted) {
        setState(() {
          _testing = false;
          _testTone = JiyueBadgeTone.ok;
          _testMessage =
              tr('Memos OK (${stopwatch.elapsedMilliseconds}ms, HTTP ${resp.statusCode})', 'Memos OK (${stopwatch.elapsedMilliseconds}ms, HTTP ${resp.statusCode})');
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _testing = false;
          _testTone = JiyueBadgeTone.danger;
          _testMessage = tr('Error al conectar Memos: $e', 'Memos failed: $e');
        });
      }
    } finally {
      client.close();
    }
  }

  Future<void> _saveConfig() async {
    final endpoint = _endpointCtrl.text.trim();
    final token = _tokenCtrl.text.trim();

    if (endpoint.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('La URL no puede estar vacía', 'URL cannot be empty'))),
      );
      return;
    }

    final newCfg = ExportedMemosConfig(
      endpoint: endpoint,
      token: token,
    );

    await widget.vaultService.saveMemosConfig(newCfg);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Memos guardado', 'Memos config saved'))),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;

    return JiyueModalSheet(
      colors: colors,
      icon: 'calendar',
      title: tr('Configuración de Memos', 'Memos Settings'),
      subtitle: tr('Conecta tu servidor Memos', 'Connect self-hosted Memos'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          JiyueTextField(
            colors: colors,
            controller: _endpointCtrl,
            label: tr('URL del servidor', 'Endpoint URL'),
            hintText: tr('ej. https://memos.example.com', 'e.g. https://memos.example.com'),
          ),
          const SizedBox(height: 12),
          JiyueTextField(
            colors: colors,
            controller: _tokenCtrl,
            obscureText: true,
            label: tr('Token de acceso', 'Access Token'),
            hintText: tr('ej. memos_pat_xxx', 'e.g. memos_pat_xxx'),
          ),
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
                  label: _testing ? tr('Conectando...', 'Connecting...') : tr('Probar', 'Test'),
                  icon: 'bolt',
                  loading: _testing,
                  kind: JiyueButtonKind.secondary,
                  expand: true,
                  onPressed: _testing ? null : _testMemosConnection,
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
        ],
      ),
    );
  }
}
