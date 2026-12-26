import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../bridge/vault_service.dart';
import '../services/i18n.dart';
import '../theme/jiyue_theme.dart';
import '../widgets/jiyue_controls.dart';
import '../widgets/jiyue_icon.dart';

class _Flashcard {
  final String id;
  final String title;
  final String front;
  final String back;
  final bool isCloze;

  _Flashcard({
    required this.id,
    required this.title,
    required this.front,
    required this.back,
    required this.isCloze,
  });
}

class _Sm2State {
  double ease;
  int interval;
  int reps;
  int dueDay;

  _Sm2State({
    this.ease = 2.5,
    this.interval = 0,
    this.reps = 0,
    this.dueDay = 0,
  });

  factory _Sm2State.fromJson(Map<String, dynamic> j) => _Sm2State(
        ease: (j['ease'] as num?)?.toDouble() ?? 2.5,
        interval: j['interval'] as int? ?? 0,
        reps: j['reps'] as int? ?? 0,
        dueDay: j['dueDay'] as int? ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'ease': ease,
        'interval': interval,
        'reps': reps,
        'dueDay': dueDay,
      };
}

/// SM-2 Spaced Repetition flashcard reviewer (extracts Q:/A:, ::, and {{cloze}}).
class FlashcardsPage extends StatefulWidget {
  final VaultService vaultService;
  final JiyueThemeColors colors;
  final String? singleNotePath;

  const FlashcardsPage({
    super.key,
    required this.vaultService,
    required this.colors,
    this.singleNotePath,
  });

  @override
  State<FlashcardsPage> createState() => _FlashcardsPageState();
}

class _FlashcardsPageState extends State<FlashcardsPage> {
  final List<_Flashcard> _queue = [];
  Map<String, _Sm2State> _progress = {};
  int _index = 0;
  int _totalFound = 0;
  int _scope = 0;
  bool _revealed = false;
  bool _loading = true;

  String get _prefsKey =>
      'opal_flashcards_${widget.vaultService.activeVault?.id ?? "default"}';

  int get _today => DateTime.now().millisecondsSinceEpoch ~/ 86400000;

  @override
  void initState() {
    super.initState();
    _scope = widget.singleNotePath != null ? 0 : 1;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _progress = decoded.map(
        (k, v) => MapEntry(k, _Sm2State.fromJson(v as Map<String, dynamic>)),
      );
    }

    final found = <_Flashcard>[];
    if (_scope == 0 && widget.singleNotePath != null) {
      final note = await widget.vaultService.getNote(widget.singleNotePath!);
      if (note != null) {
        found.addAll(_extract(note.path, note.title, note.content));
      }
    } else {
      final list = await widget.vaultService.listNotes();
      for (final s in list) {
        final note = await widget.vaultService.getNote(s.path);
        if (note != null) {
          found.addAll(_extract(note.path, note.title, note.content));
        }
      }
    }

    final due = found
        .where((c) => (_progress[c.id]?.dueDay ?? 0) <= _today)
        .toList();

    if (mounted) {
      setState(() {
        _totalFound = found.length;
        _index = 0;
        _revealed = false;
        _queue
          ..clear()
          ..addAll(due);
        _loading = false;
      });
    }
  }

  List<_Flashcard> _extract(String path, String title, String content) {
    final out = <_Flashcard>[];
    final lines = content.replaceAll('\r\n', '\n').split('\n');
    var inFence = false;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.startsWith('```') || line.startsWith('~~~')) {
        inFence = !inFence;
        continue;
      }
      if (inFence) continue;
      if ((line.startsWith('Q:') || line.startsWith('q:')) && i + 1 < lines.length) {
        final next = lines[i + 1].trim();
        if (next.startsWith('A:') || next.startsWith('a:')) {
          final q = line.substring(2).trim();
          final a = next.substring(2).trim();
          if (q.isNotEmpty && a.isNotEmpty) {
            out.add(_Flashcard(id: '$path:qa:$q', title: title, front: q, back: a, isCloze: false));
            i++;
            continue;
          }
        }
      }
      if (line.contains('::') && !line.contains('http')) {
        final parts = line.split('::');
        final f = parts.first.trim();
        final b = parts.sublist(1).join('::').trim();
        if (f.isNotEmpty && b.isNotEmpty) {
          out.add(_Flashcard(id: '$path:sep:$f', title: title, front: f, back: b, isCloze: false));
          continue;
        }
      }
      final cm = RegExp(r'\{\{([^}]+)\}\}').firstMatch(line);
      if (cm != null) {
        final ans = cm.group(1)!.trim();
        if (ans.isNotEmpty) {
          final prompt = line.replaceRange(cm.start, cm.end, '[...]');
          out.add(_Flashcard(id: '$path:cloze:$ans', title: title, front: prompt, back: ans, isCloze: true));
        }
      }
    }
    return out;
  }

  Future<void> _grade(int q) async {
    final card = _queue[_index];
    final prev = _progress[card.id] ?? _Sm2State();
    var ease = prev.ease + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02));
    if (ease < 1.3) ease = 1.3;
    int reps;
    int interval;
    if (q < 3) {
      reps = 0;
      interval = 1;
    } else if (prev.reps == 0) {
      reps = 1;
      interval = 1;
    } else if (prev.reps == 1) {
      reps = 2;
      interval = 6;
    } else {
      final bonus = q == 5 ? 1.3 : (q == 3 ? 0.85 : 1.0);
      reps = prev.reps + 1;
      interval = (prev.interval * ease * bonus).round().clamp(1, 3650);
    }
    _progress[card.id] = _Sm2State(
      ease: ease,
      interval: interval,
      reps: reps,
      dueDay: _today + interval,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(_progress.map((k, v) => MapEntry(k, v.toJson()))),
    );
    if (mounted) {
      setState(() {
        _index++;
        _revealed = false;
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
          tr('Tarjetas (SM-2)', 'Flashcards (SM-2)'),
          style: TextStyle(color: colors.textPrimary, fontSize: JiyueTokens.fontMd),
        ),
      ),
      body: Column(
        children: [
          if (widget.singleNotePath != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: JiyueSegmented(
                colors: colors,
                fullWidth: true,
                selectedIndex: _scope,
                items: [
                  (tr('Nota actual', 'Current Note'), null),
                  (tr('Toda la bóveda', 'Entire Vault'), null),
                ],
                onChanged: (idx) {
                  if (_scope != idx) {
                    setState(() => _scope = idx);
                    _load();
                  }
                },
              ),
            ),
          Expanded(
            child: _loading
          ? Center(child: CircularProgressIndicator(color: colors.accent))
          : _index >= _queue.length
              ? JiyueEmptyState(
                  colors: colors,
                  icon: 'check',
                  title: _totalFound == 0
                      ? tr('Sin tarjetas en tus notas', 'No flashcards found')
                      : tr('¡Todo repasado por hoy!', 'All caught up!'),
                  subtitle: tr(
                    'Usa «Q:/A:», «Pregunta :: Respuesta» o «{{hueco}}».',
                    'Use "Q:/A:", "Front :: Back", or "{{cloze}}".',
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      JiyueSectionCard(
                        colors: colors,
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_queue[_index].title} · ${_queue[_index].isCloze ? "Cloze" : "Q/A"} (${_queue.length - _index})',
                              style: TextStyle(color: colors.textMuted, fontSize: JiyueTokens.fontXs),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _queue[_index].front,
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (_revealed) ...[
                              const SizedBox(height: 16),
                              JiyueDivider(colors: colors),
                              const SizedBox(height: 16),
                              Text(
                                _queue[_index].back,
                                style: TextStyle(color: colors.accent, fontSize: 17),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (!_revealed)
                        JiyueButton(
                          colors: colors,
                          label: tr('Mostrar respuesta', 'Show Answer'),
                          icon: 'eye',
                          kind: JiyueButtonKind.primary,
                          size: JiyueControlSize.lg,
                          expand: true,
                          onPressed: () => setState(() => _revealed = true),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            JiyueButton(colors: colors, label: tr('Otra vez', 'Again'), kind: JiyueButtonKind.secondary, size: JiyueControlSize.sm, onPressed: () => _grade(1)),
                            JiyueButton(colors: colors, label: tr('Difícil', 'Hard'), kind: JiyueButtonKind.secondary, size: JiyueControlSize.sm, onPressed: () => _grade(2)),
                            JiyueButton(colors: colors, label: 'OK', kind: JiyueButtonKind.secondary, size: JiyueControlSize.sm, onPressed: () => _grade(3)),
                            JiyueButton(colors: colors, label: tr('Bien', 'Good'), kind: JiyueButtonKind.primary, size: JiyueControlSize.sm, onPressed: () => _grade(4)),
                            JiyueButton(colors: colors, label: tr('Fácil', 'Easy'), kind: JiyueButtonKind.secondary, size: JiyueControlSize.sm, onPressed: () => _grade(5)),
                          ],
                        ),
                    ],
                  ),
                ),
          ),
        ],
      ),
    );
  }
}
