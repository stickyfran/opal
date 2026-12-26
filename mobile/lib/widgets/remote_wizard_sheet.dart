import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import '../bridge/vault_service.dart';
import '../models/sync_config.dart';
import '../services/i18n.dart';
import '../theme/jiyue_theme.dart';
import 'jiyue_controls.dart';
import 'jiyue_icon.dart';

enum RemoteWizardMode { newVault, linkAndSync, importNotes }

enum RemoteWizardProtocol { webdav, gitHttps }

/// Assistant wizard for creating, linking/syncing, or importing notes from
/// external WebDAV servers or Git HTTPS repositories (GitHub, GitLab, Gitea).
class RemoteWizardSheet extends StatefulWidget {
  final VaultService vaultService;
  final JiyueThemeColors colors;
  final RemoteWizardMode initialMode;

  const RemoteWizardSheet({
    super.key,
    required this.vaultService,
    required this.colors,
    this.initialMode = RemoteWizardMode.newVault,
  });

  static Future<bool> show(
    BuildContext context, {
    required VaultService vaultService,
    required JiyueThemeColors colors,
    RemoteWizardMode initialMode = RemoteWizardMode.newVault,
  }) async {
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RemoteWizardSheet(
        vaultService: vaultService,
        colors: colors,
        initialMode: initialMode,
      ),
    );
    return res == true;
  }

  @override
  State<RemoteWizardSheet> createState() => _RemoteWizardSheetState();
}

class _RemoteWizardSheetState extends State<RemoteWizardSheet> {
  late RemoteWizardMode _mode;
  RemoteWizardProtocol _protocol = RemoteWizardProtocol.webdav;

  final _vaultNameCtrl = TextEditingController();
  final _subfolderCtrl = TextEditingController(text: 'Imported');

  // WebDAV fields
  final _davUrlCtrl = TextEditingController();
  final _davUserCtrl = TextEditingController();
  final _davPassCtrl = TextEditingController();
  final _davRootCtrl = TextEditingController(text: '/');

  // Git HTTPS fields
  final _gitUrlCtrl = TextEditingController();
  final _gitBranchCtrl = TextEditingController(text: 'main');
  final _gitTokenCtrl = TextEditingController();

  bool _busy = false;
  String? _statusMessage;
  JiyueBadgeTone _statusTone = JiyueBadgeTone.neutral;

  static const Set<String> _allowedExts = {
    'md',
    'markdown',
    'txt',
    'png',
    'jpg',
    'jpeg',
    'gif',
    'webp',
    'svg',
    'pdf',
  };

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    final dav = widget.vaultService.webdavConfig;
    if (dav != null) {
      _davUrlCtrl.text = dav.endpoint;
      _davUserCtrl.text = dav.username;
      _davPassCtrl.text = dav.password;
      _davRootCtrl.text = dav.root.isEmpty ? '/' : dav.root;
    }
  }

  @override
  void dispose() {
    _vaultNameCtrl.dispose();
    _subfolderCtrl.dispose();
    _davUrlCtrl.dispose();
    _davUserCtrl.dispose();
    _davPassCtrl.dispose();
    _davRootCtrl.dispose();
    _gitUrlCtrl.dispose();
    _gitBranchCtrl.dispose();
    _gitTokenCtrl.dispose();
    super.dispose();
  }

  void _setStatus(String message, JiyueBadgeTone tone) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _statusTone = tone;
    });
  }

  String _sanitizeSubfolder(String raw) {
    final segments = raw
        .replaceAll('\\', '/')
        .split('/')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && s != '.' && s != '..')
        .toList();
    return segments.join('/');
  }

  bool _isAllowedFile(String path) {
    final clean = path.toLowerCase();
    final dot = clean.lastIndexOf('.');
    if (dot < 0 || dot == clean.length - 1) return false;
    return _allowedExts.contains(clean.substring(dot + 1));
  }

  String _basicAuth(String user, String pass) {
    final bytes = utf8.encode('$user:$pass');
    return 'Basic ${base64Encode(bytes)}';
  }

  String _joinUrl(String base, String rel) {
    final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final r = rel.startsWith('/') ? rel : '/$rel';
    return '$b$r';
  }

  Future<void> _testWebDav() async {
    final url = _davUrlCtrl.text.trim();
    if (url.isEmpty) {
      _setStatus(tr('Introduce la URL del servidor WebDAV', 'Enter the WebDAV server URL'), JiyueBadgeTone.warn);
      return;
    }
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final target = Uri.parse(_joinUrl(url, _davRootCtrl.text.trim()));
      final req = await client.openUrl('PROPFIND', target);
      req.headers.set('Depth', '0');
      if (_davUserCtrl.text.trim().isNotEmpty) {
        req.headers.set('Authorization', _basicAuth(_davUserCtrl.text.trim(), _davPassCtrl.text));
      }
      final resp = await req.close();
      await resp.drain<void>();
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        _setStatus(
          tr('Conexión WebDAV correcta (HTTP ${resp.statusCode})', 'WebDAV connection successful (HTTP ${resp.statusCode})'),
          JiyueBadgeTone.ok,
        );
      } else {
        _setStatus(
          tr('El servidor respondió HTTP ${resp.statusCode}', 'Server responded with HTTP ${resp.statusCode}'),
          JiyueBadgeTone.danger,
        );
      }
    } catch (e) {
      _setStatus(tr('Error de conexión: $e', 'Connection error: $e'), JiyueBadgeTone.danger);
    } finally {
      client.close(force: true);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runPrimaryAction() async {
    if (_protocol == RemoteWizardProtocol.webdav) {
      await _runWebDavAction();
    } else {
      await _runGitAction();
    }
  }

  Future<void> _runWebDavAction() async {
    final endpoint = _davUrlCtrl.text.trim();
    final user = _davUserCtrl.text.trim();
    final pass = _davPassCtrl.text;
    final root = _davRootCtrl.text.trim();

    if (endpoint.isEmpty) {
      _setStatus(tr('Introduce la URL del servidor WebDAV', 'Enter the WebDAV server URL'), JiyueBadgeTone.warn);
      return;
    }

    setState(() {
      _busy = true;
      _statusMessage = tr('Conectando con WebDAV...', 'Connecting to WebDAV...');
      _statusTone = JiyueBadgeTone.neutral;
    });

    try {
      final cfg = WebDavConfig(
        endpoint: endpoint,
        username: user,
        password: pass,
        root: root,
      );

      if (_mode == RemoteWizardMode.newVault) {
        final name = _vaultNameCtrl.text.trim().isEmpty
            ? tr('Bóveda WebDAV', 'WebDAV Vault')
            : _vaultNameCtrl.text.trim();
        await widget.vaultService.importCloudVault(name: name, webdav: cfg);
        final report = await widget.vaultService.executeSync();
        if (!mounted) return;
        if (report.success) {
          Navigator.of(context).pop(true);
        } else {
          // Fallback: pull files directly via HTTP PROPFIND/GET if native sync engine isn't loaded.
          final pulled = await _pullWebDavFiles(cfg, targetSubfolder: '');
          _setStatus(
            pulled > 0
                ? tr('Bóveda creada con $pulled archivos descargados', 'Vault created with $pulled downloaded files')
                : report.message,
            pulled > 0 ? JiyueBadgeTone.ok : JiyueBadgeTone.warn,
          );
          if (pulled > 0 && mounted) Navigator.of(context).pop(true);
        }
      } else if (_mode == RemoteWizardMode.linkAndSync) {
        await widget.vaultService.saveWebDavConfig(cfg);
        final report = await widget.vaultService.executeSync();
        if (!mounted) return;
        _setStatus(
          report.message,
          report.success ? JiyueBadgeTone.ok : JiyueBadgeTone.warn,
        );
        if (report.success) Navigator.of(context).pop(true);
      } else {
        if (!widget.vaultService.hasActiveVault) {
          _setStatus(tr('Abre o crea una bóveda primero', 'Open or create a vault first'), JiyueBadgeTone.warn);
          return;
        }
        final sub = _sanitizeSubfolder(_subfolderCtrl.text);
        final count = await _pullWebDavFiles(cfg, targetSubfolder: sub);
        if (!mounted) return;
        if (count > 0) {
          _setStatus(
            tr('Se importaron $count archivos desde WebDAV', 'Imported $count files from WebDAV'),
            JiyueBadgeTone.ok,
          );
          Navigator.of(context).pop(true);
        } else {
          _setStatus(
            tr('No se encontraron archivos Markdown o imágenes', 'No Markdown or image files found'),
            JiyueBadgeTone.warn,
          );
        }
      }
    } catch (e) {
      _setStatus(tr('Error: $e', 'Error: $e'), JiyueBadgeTone.danger);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<int> _pullWebDavFiles(
    WebDavConfig cfg, {
    required String targetSubfolder,
  }) async {
    final basePath = widget.vaultService.vaultPath;
    if (basePath.isEmpty) return 0;

    final startUrl = _joinUrl(cfg.endpoint, cfg.root);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    var downloaded = 0;

    try {
      final files = await _listWebDavRecursive(
        client,
        startUrl,
        cfg.username,
        cfg.password,
        maxDepth: 4,
      );
      final baseUri = Uri.parse(startUrl.endsWith('/') ? startUrl : '$startUrl/');
      final sep = Platform.pathSeparator;

      for (final fileUri in files) {
        final fullPath = fileUri.path;
        final basePrefix = baseUri.path;
        var rel = fullPath.startsWith(basePrefix)
            ? fullPath.substring(basePrefix.length)
            : fileUri.pathSegments.last;
        try {
          rel = Uri.decodeComponent(rel);
        } catch (_) {}
        rel = _sanitizeSubfolder(rel);
        if (rel.isEmpty || !_isAllowedFile(rel)) continue;

        final req = await client.getUrl(fileUri);
        if (cfg.username.isNotEmpty) {
          req.headers.set('Authorization', _basicAuth(cfg.username, cfg.password));
        }
        final resp = await req.close();
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          await resp.drain<void>();
          continue;
        }
        final bytes = await resp.fold<List<int>>([], (acc, b) => acc..addAll(b));
        final destRel = targetSubfolder.isEmpty ? rel : '$targetSubfolder/$rel';
        final outFile = File('$basePath$sep${destRel.split('/').join(sep)}');
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(bytes);
        downloaded++;
      }
    } finally {
      client.close(force: true);
    }
    return downloaded;
  }

  Future<List<Uri>> _listWebDavRecursive(
    HttpClient client,
    String dirUrl,
    String user,
    String pass, {
    required int maxDepth,
  }) async {
    if (maxDepth < 0) return const [];
    final normalized = dirUrl.endsWith('/') ? dirUrl : '$dirUrl/';
    final uri = Uri.parse(normalized);
    final req = await client.openUrl('PROPFIND', uri);
    req.headers.set('Depth', '1');
    if (user.isNotEmpty) {
      req.headers.set('Authorization', _basicAuth(user, pass));
    }
    final resp = await req.close();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      await resp.drain<void>();
      return const [];
    }
    final xml = await utf8.decoder.bind(resp).join();
    final hrefRe = RegExp(r'<[^>]*href[^>]*>([^<]+)</[^>]*href>', caseSensitive: false);
    final out = <Uri>[];
    final seen = <String>{};

    for (final m in hrefRe.allMatches(xml)) {
      final rawHref = (m.group(1) ?? '').trim();
      if (rawHref.isEmpty) continue;
      final resolved = uri.resolve(rawHref);
      if (resolved.path == uri.path) continue;
      if (!seen.add(resolved.toString())) continue;
      if (resolved.path.endsWith('/')) {
        final nested = await _listWebDavRecursive(
          client,
          resolved.toString(),
          user,
          pass,
          maxDepth: maxDepth - 1,
        );
        out.addAll(nested);
      } else {
        out.add(resolved);
      }
    }
    return out;
  }

  Future<void> _runGitAction() async {
    final rawUrl = _gitUrlCtrl.text.trim();
    final branch = _gitBranchCtrl.text.trim().isEmpty ? 'main' : _gitBranchCtrl.text.trim();
    final token = _gitTokenCtrl.text.trim();

    if (rawUrl.isEmpty) {
      _setStatus(tr('Introduce la URL HTTPS del repositorio Git', 'Enter the Git HTTPS repository URL'), JiyueBadgeTone.warn);
      return;
    }

    final repo = _parseGitRepoUrl(rawUrl);
    if (repo == null) {
      _setStatus(
        tr('URL no válida. Usa GitHub, GitLab o Gitea HTTPS.', 'Invalid URL. Use a GitHub, GitLab, or Gitea HTTPS URL.'),
        JiyueBadgeTone.danger,
      );
      return;
    }

    setState(() {
      _busy = true;
      _statusMessage = tr('Consultando repositorio Git...', 'Fetching Git repository...');
      _statusTone = JiyueBadgeTone.neutral;
    });

    try {
      if (_mode == RemoteWizardMode.newVault) {
        final name = _vaultNameCtrl.text.trim().isEmpty
            ? repo.repoName
            : _vaultNameCtrl.text.trim();
        await widget.vaultService.createLocalVault(name);
      } else if (!widget.vaultService.hasActiveVault) {
        _setStatus(tr('Abre o crea una bóveda primero', 'Open or create a vault first'), JiyueBadgeTone.warn);
        return;
      }

      final targetSub = _mode == RemoteWizardMode.importNotes
          ? _sanitizeSubfolder(_subfolderCtrl.text)
          : '';
      final count = await _fetchGitRepoFiles(repo, branch, token, targetSub);

      if (!mounted) return;
      if (count > 0) {
        final note = _mode == RemoteWizardMode.linkAndSync
            ? tr(
                'Se sincronizaron $count archivos desde Git (para push usa escritorio o WebDAV/S3)',
                'Pulled $count files from Git (for push use desktop or WebDAV/S3)',
              )
            : tr('Descargados $count archivos desde ${repo.owner}/${repo.repoName}', 'Downloaded $count files from ${repo.owner}/${repo.repoName}');
        _setStatus(note, JiyueBadgeTone.ok);
        Navigator.of(context).pop(true);
      } else {
        _setStatus(
          tr('No se pudieron descargar archivos. Revisa rama o token.', 'Could not download files. Check branch or token.'),
          JiyueBadgeTone.warn,
        );
      }
    } catch (e) {
      _setStatus(tr('Error al descargar Git: $e', 'Git fetch error: $e'), JiyueBadgeTone.danger);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  _GitRepoRef? _parseGitRepoUrl(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'\.git$'), '');
    final uri = Uri.tryParse(cleaned);
    if (uri == null || uri.host.isEmpty) return null;
    final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segs.length < 2) return null;
    return _GitRepoRef(
      host: uri.host,
      scheme: uri.scheme.isEmpty ? 'https' : uri.scheme,
      owner: segs[segs.length - 2],
      repoName: segs.last,
    );
  }

  Future<int> _fetchGitRepoFiles(
    _GitRepoRef repo,
    String branch,
    String token,
    String targetSubfolder,
  ) async {
    final basePath = widget.vaultService.vaultPath;
    if (basePath.isEmpty) return 0;

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    var saved = 0;
    try {
      final hostLower = repo.host.toLowerCase();
      final sep = Platform.pathSeparator;

      if (hostLower == 'github.com') {
        final treeUri = Uri.parse(
          'https://api.github.com/repos/${repo.owner}/${repo.repoName}/git/trees/${Uri.encodeComponent(branch)}?recursive=1',
        );
        final req = await client.getUrl(treeUri);
        req.headers.set('User-Agent', 'Opal-Mobile');
        req.headers.set('Accept', 'application/vnd.github+json');
        if (token.isNotEmpty) {
          req.headers.set('Authorization', 'Bearer $token');
        }
        final resp = await req.close();
        if (resp.statusCode != 200) {
          await resp.drain<void>();
          return 0;
        }
        final json = jsonDecode(await utf8.decoder.bind(resp).join()) as Map<String, dynamic>;
        final tree = (json['tree'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>();

        for (final entry in tree) {
          if (entry['type'] != 'blob') continue;
          final relPath = (entry['path'] as String? ?? '').trim();
          if (relPath.isEmpty || !_isAllowedFile(relPath)) continue;
          final rawUri = Uri.parse(
            'https://raw.githubusercontent.com/${repo.owner}/${repo.repoName}/${Uri.encodeComponent(branch)}/$relPath',
          );
          final fileReq = await client.getUrl(rawUri);
          fileReq.headers.set('User-Agent', 'Opal-Mobile');
          if (token.isNotEmpty) {
            fileReq.headers.set('Authorization', 'Bearer $token');
          }
          final fileResp = await fileReq.close();
          if (fileResp.statusCode != 200) {
            await fileResp.drain<void>();
            continue;
          }
          final bytes = await fileResp.fold<List<int>>([], (acc, b) => acc..addAll(b));
          final cleanRel = _sanitizeSubfolder(relPath);
          if (cleanRel.isEmpty) continue;
          final destRel = targetSubfolder.isEmpty ? cleanRel : '$targetSubfolder/$cleanRel';
          final outFile = File('$basePath$sep${destRel.split('/').join(sep)}');
          await outFile.parent.create(recursive: true);
          await outFile.writeAsBytes(bytes);
          saved++;
        }
      } else {
        // Generic Gitea / GitLab fallback: list root tree via API
        final isGitLab = hostLower.contains('gitlab');
        final apiUri = isGitLab
            ? Uri.parse(
                '${repo.scheme}://${repo.host}/api/v4/projects/${Uri.encodeComponent('${repo.owner}/${repo.repoName}')}/repository/tree?ref=${Uri.encodeComponent(branch)}&recursive=true&per_page=100',
              )
            : Uri.parse(
                '${repo.scheme}://${repo.host}/api/v1/repos/${repo.owner}/${repo.repoName}/git/trees/${Uri.encodeComponent(branch)}?recursive=1',
              );
        final req = await client.getUrl(apiUri);
        req.headers.set('User-Agent', 'Opal-Mobile');
        if (token.isNotEmpty) {
          req.headers.set(isGitLab ? 'PRIVATE-TOKEN' : 'Authorization', isGitLab ? token : 'token $token');
        }
        final resp = await req.close();
        if (resp.statusCode != 200) {
          await resp.drain<void>();
          return 0;
        }
        final body = jsonDecode(await utf8.decoder.bind(resp).join());
        final items = isGitLab
            ? (body as List<dynamic>).whereType<Map<String, dynamic>>()
            : ((body as Map<String, dynamic>)['tree'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>();

        for (final entry in items) {
          final type = entry['type'] as String? ?? '';
          if (type != 'blob') continue;
          final relPath = (entry['path'] as String? ?? '').trim();
          if (relPath.isEmpty || !_isAllowedFile(relPath)) continue;
          final rawUri = isGitLab
              ? Uri.parse(
                  '${repo.scheme}://${repo.host}/api/v4/projects/${Uri.encodeComponent('${repo.owner}/${repo.repoName}')}/repository/files/${Uri.encodeComponent(relPath)}/raw?ref=${Uri.encodeComponent(branch)}',
                )
              : Uri.parse(
                  '${repo.scheme}://${repo.host}/${repo.owner}/${repo.repoName}/raw/branch/${Uri.encodeComponent(branch)}/$relPath',
                );
          final fileReq = await client.getUrl(rawUri);
          fileReq.headers.set('User-Agent', 'Opal-Mobile');
          if (token.isNotEmpty) {
            fileReq.headers.set(isGitLab ? 'PRIVATE-TOKEN' : 'Authorization', isGitLab ? token : 'token $token');
          }
          final fileResp = await fileReq.close();
          if (fileResp.statusCode != 200) {
            await fileResp.drain<void>();
            continue;
          }
          final bytes = await fileResp.fold<List<int>>([], (acc, b) => acc..addAll(b));
          final cleanRel = _sanitizeSubfolder(relPath);
          if (cleanRel.isEmpty) continue;
          final destRel = targetSubfolder.isEmpty ? cleanRel : '$targetSubfolder/$cleanRel';
          final outFile = File('$basePath$sep${destRel.split('/').join(sep)}');
          await outFile.parent.create(recursive: true);
          await outFile.writeAsBytes(bytes);
          saved++;
        }
      }
    } finally {
      client.close(force: true);
    }
    return saved;
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return JiyueModalSheet(
      colors: colors,
      icon: 'download',
      title: tr('Asistente Git / WebDAV', 'Git / WebDAV Wizard'),
      subtitle: tr(
        'Empieza una bóveda, vincula sincronización o importa notas externas.',
        'Start a vault, link sync, or import external notes.',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JiyueSectionHeader(
            colors: colors,
            title: tr('Modo', 'Mode'),
            padding: const EdgeInsets.only(bottom: 6),
          ),
          JiyueSegmented(
            colors: colors,
            fullWidth: true,
            selectedIndex: _mode.index,
            items: [
              (tr('Nueva', 'New'), null),
              (tr('Sincronizar', 'Link & Sync'), null),
              (tr('Importar', 'Import'), null),
            ],
            onChanged: (i) => setState(() {
              _mode = RemoteWizardMode.values[i];
              _statusMessage = null;
            }),
          ),
          const SizedBox(height: 12),
          JiyueSectionHeader(
            colors: colors,
            title: tr('Protocolo', 'Protocol'),
            padding: const EdgeInsets.only(bottom: 6),
          ),
          JiyueSegmented(
            colors: colors,
            fullWidth: true,
            selectedIndex: _protocol.index,
            items: const [
              ('WebDAV', 'folder'),
              ('Git HTTPS', 'link'),
            ],
            onChanged: (i) => setState(() {
              _protocol = RemoteWizardProtocol.values[i];
              _statusMessage = null;
            }),
          ),
          const SizedBox(height: 14),

          if (_mode == RemoteWizardMode.newVault) ...[
            JiyueTextField(
              colors: colors,
              controller: _vaultNameCtrl,
              label: tr('Nombre de la bóveda', 'Vault name'),
              hintText: tr('Mi bóveda', 'My Vault'),
            ),
            const SizedBox(height: 12),
          ],

          if (_mode == RemoteWizardMode.importNotes) ...[
            JiyueTextField(
              colors: colors,
              controller: _subfolderCtrl,
              label: tr('Subcarpeta de destino', 'Destination subfolder'),
              hintText: 'Imported',
            ),
            const SizedBox(height: 12),
          ],

          if (_protocol == RemoteWizardProtocol.webdav) ...[
            JiyueTextField(
              colors: colors,
              controller: _davUrlCtrl,
              label: tr('URL del servidor WebDAV', 'WebDAV server URL'),
              hintText: 'https://cloud.example.com/remote.php/dav/files/user/',
            ),
            const SizedBox(height: 10),
            JiyueTextField(
              colors: colors,
              controller: _davRootCtrl,
              label: tr('Carpeta remota', 'Remote folder'),
              hintText: '/Opal',
            ),
            const SizedBox(height: 10),
            JiyueTextField(
              colors: colors,
              controller: _davUserCtrl,
              label: tr('Usuario', 'Username'),
              hintText: tr('Opcional si es público', 'Optional if public'),
            ),
            const SizedBox(height: 10),
            JiyueTextField(
              colors: colors,
              controller: _davPassCtrl,
              label: tr('Contraseña / token de app', 'Password / app token'),
              obscureText: true,
              hintText: '••••••••',
            ),
          ] else ...[
            JiyueTextField(
              colors: colors,
              controller: _gitUrlCtrl,
              label: tr('URL del repositorio HTTPS', 'HTTPS repository URL'),
              hintText: 'https://github.com/user/notes',
            ),
            const SizedBox(height: 10),
            JiyueTextField(
              colors: colors,
              controller: _gitBranchCtrl,
              label: tr('Rama', 'Branch'),
              hintText: 'main',
            ),
            const SizedBox(height: 10),
            JiyueTextField(
              colors: colors,
              controller: _gitTokenCtrl,
              label: tr('Token personal (PAT, opcional)', 'Personal Access Token (optional)'),
              obscureText: true,
              hintText: tr('Necesario para repos privados', 'Required for private repos'),
            ),
            const SizedBox(height: 8),
            JiyueBanner(
              colors: colors,
              tone: JiyueBadgeTone.neutral,
              icon: 'info-circle',
              message: tr(
                'Android descarga archivos vía HTTPS API (sin CLI git). Para push bidireccional usa Opal escritorio o WebDAV/S3.',
                'Android pulls files via HTTPS API (no git CLI). For two-way push use Opal desktop or WebDAV/S3.',
              ),
            ),
          ],

          if (_statusMessage != null) ...[
            const SizedBox(height: 12),
            JiyueBanner(
              colors: colors,
              tone: _statusTone,
              icon: _statusTone == JiyueBadgeTone.ok
                  ? 'check'
                  : (_statusTone == JiyueBadgeTone.danger ? 'alert-triangle' : 'info-circle'),
              message: _statusMessage!,
            ),
          ],

          const SizedBox(height: 16),
          Row(
            children: [
              if (_protocol == RemoteWizardProtocol.webdav) ...[
                Expanded(
                  child: JiyueButton(
                    colors: colors,
                    label: tr('Probar', 'Test'),
                    icon: 'refresh',
                    kind: JiyueButtonKind.secondary,
                    size: JiyueControlSize.md,
                    loading: _busy,
                    expand: true,
                    onPressed: _busy ? null : _testWebDav,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: JiyueButton(
                  colors: colors,
                  label: switch (_mode) {
                    RemoteWizardMode.newVault => tr('Crear y descargar', 'Create & Pull'),
                    RemoteWizardMode.linkAndSync => tr('Vincular y sincronizar', 'Link & Sync'),
                    RemoteWizardMode.importNotes => tr('Importar ahora', 'Import Now'),
                  },
                  icon: 'download',
                  kind: JiyueButtonKind.primary,
                  size: JiyueControlSize.md,
                  loading: _busy,
                  expand: true,
                  onPressed: _busy ? null : _runPrimaryAction,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GitRepoRef {
  final String scheme;
  final String host;
  final String owner;
  final String repoName;

  const _GitRepoRef({
    required this.scheme,
    required this.host,
    required this.owner,
    required this.repoName,
  });
}
