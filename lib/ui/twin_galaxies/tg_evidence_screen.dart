import 'package:material_ui/material_ui.dart';

import '../../services/twin_galaxies/tg_client.dart';
import '../../services/twin_galaxies/tg_evidence.dart';
import '../../services/twin_galaxies/tg_models.dart';
import '../../services/twin_galaxies/tg_sanitize.dart';
import '../../store.dart';
import '../premium.dart';
import 'tg_widgets.dart';

/// Premium: opens the evidence planner for a linked game.
Future<void> openEvidencePlanner(
  BuildContext context,
  AppStore store,
  TgLink link, {
  TgTrack? track,
}) async {
  if (!await requirePremium(context, store, PremiumFeature.twinGalaxies)) {
    return;
  }
  if (!context.mounted) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => TgEvidenceScreen(store: store, link: link, track: track),
    ),
  );
}

/// "Evidence planning guidance": fixed-choice questions about a recorded
/// run, sent with the track's identifiers to Twin Galaxies' planner. Shows
/// what TG sends back (open questions, limitations, alternatives) with TG's
/// disclaimer, and never a pass or fail of our own.
class TgEvidenceScreen extends StatefulWidget {
  const TgEvidenceScreen({
    super.key,
    required this.store,
    required this.link,
    this.track,
  });

  final AppStore store;
  final TgLink link;
  final TgTrack? track;

  @override
  State<TgEvidenceScreen> createState() => _TgEvidenceScreenState();
}

class _TgEvidenceScreenState extends State<TgEvidenceScreen> {
  TgTrack? _track;
  Map<String, String> _answers = {};
  Map<String, Object?>? _result;
  Object? _error;
  bool _loadingTrack = false;
  bool _asking = false;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _track = widget.track;
    _loadAnswers();
    if (_track == null) _loadTrack();
  }

  Future<void> _loadAnswers() async {
    final saved = await widget.store.repo.getEvidenceAnswers(
      widget.link.gameId,
    );
    if (!mounted || saved == null) return;
    // Answers given for another track don't carry over.
    if (saved.variationId != widget.link.tgVariationId) return;
    setState(() {
      _answers = Map.of(saved.answers);
      // Coming back to saved answers: start on the review.
      if (_answers.isNotEmpty) _step = _count;
    });
  }

  Future<void> _loadTrack() async {
    setState(() {
      _loadingTrack = true;
      _error = null;
    });
    try {
      final res = await widget.store.twinGalaxies.rulesFor(widget.link);
      if (!mounted) return;
      setState(() {
        _track = res?.value;
        _gone = res == null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loadingTrack = false);
    }
  }

  Future<void> _answer(String key, String? value) async {
    setState(() {
      if (value == null) {
        _answers.remove(key);
      } else {
        _answers[key] = value;
      }
      _result = null;
    });
    await widget.store.repo.setEvidenceAnswers(
      widget.link.gameId,
      widget.link.tgVariationId,
      _answers,
    );
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset answers?'),
        content: const Text(
          'Your answers for this game are deleted from this phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await widget.store.repo.clearEvidenceAnswers(widget.link.gameId);
    if (mounted) {
      setState(() {
        _answers = {};
        _result = null;
        _step = 0;
      });
    }
  }

  Future<void> _ask() async {
    final t = _track;
    if (t == null || _asking) return;
    setState(() {
      _asking = true;
      _error = null;
      _result = null;
    });
    try {
      final r = await widget.store.twinGalaxies.planEvidence(t, _answers);
      if (mounted) setState(() => _result = r);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  /// Which question is showing; [_count] is the review step.
  int _step = 0;
  static int get _count => evidenceQuestions.length;

  void _go(int step) => setState(() => _step = step.clamp(0, _count));

  Future<void> _pick(EvidenceQuestion q, String value) async {
    final clear = _answers[q.key] == value;
    await _answer(q.key, clear ? null : value);
    // Picking an answer moves on; tapping it again just clears it.
    if (!clear && mounted) _go(_step + 1);
  }

  void _showHelp(EvidenceQuestion q) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(q.prompt),
      content: Text(q.help!),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  String _answerLabel(EvidenceQuestion q) {
    final v = _answers[q.key];
    for (final (value, label) in q.options) {
      if (value == v) return label;
    }
    return 'Skipped';
  }

  Widget _question(BuildContext context, EvidenceQuestion q) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Question ${_step + 1} of $_count',
          style: theme.textTheme.labelMedium,
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: (_step + 1) / (_count + 1)),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(q.prompt, style: theme.textTheme.titleLarge)),
            if (q.help != null)
              IconButton(
                key: ValueKey('tg-q-help-${q.key}'),
                tooltip: 'What does this mean?',
                icon: const Icon(Icons.info_outline),
                onPressed: () => _showHelp(q),
              ),
          ],
        ),
        const SizedBox(height: 12),
        for (final (value, label) in q.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              width: double.infinity,
              child: _answers[q.key] == value
                  ? FilledButton(
                      key: ValueKey('tg-q-${q.key}-$value'),
                      onPressed: () => _pick(q, value),
                      child: Text(label),
                    )
                  : OutlinedButton(
                      key: ValueKey('tg-q-${q.key}-$value'),
                      onPressed: () => _pick(q, value),
                      child: Text(label),
                    ),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            if (_step > 0)
              TextButton.icon(
                onPressed: () => _go(_step - 1),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back'),
              ),
            const Spacer(),
            TextButton(
              key: const ValueKey('tg-q-next'),
              onPressed: () => _go(_step + 1),
              // Skipped questions stay unknown.
              child: Text(_answers.containsKey(q.key) ? 'Next' : 'Skip'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _review(BuildContext context) {
    final theme = Theme.of(context);
    final t = _track;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your answers', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        for (var i = 0; i < _count; i++)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(evidenceQuestions[i].prompt),
            subtitle: Text(_answerLabel(evidenceQuestions[i])),
            trailing: const Icon(Icons.edit_outlined, size: 18),
            onTap: () => _go(i),
          ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const ValueKey('tg-evidence-ask'),
            onPressed: t == null || _asking ? null : _ask,
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Get guidance'),
          ),
        ),
        const SizedBox(height: 12),
        if (_asking)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _error is TgException
                  ? (_error as TgException).message
                  : 'Something went wrong.',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        if (_result != null) ...[
          Card(
            key: const ValueKey('tg-evidence-result'),
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('From Twin Galaxies', style: theme.textTheme.labelSmall),
                  const SizedBox(height: 6),
                  ..._TgResultView.build(context, _result!),
                ],
              ),
            ),
          ),
        ],
        // TG's required wording, word for word.
        Text(
          tgEvidenceDisclaimer,
          key: const ValueKey('tg-evidence-disclaimer'),
          style: theme.textTheme.bodySmall,
        ),
        TgAttribution(url: t?.pageUrl ?? widget.link.pageUrl),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Evidence planning'),
        actions: [
          IconButton(
            key: const ValueKey('tg-evidence-reset'),
            tooltip: 'Reset answers',
            icon: const Icon(Icons.restart_alt),
            onPressed: _answers.isEmpty ? null : _reset,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.link.trackTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Row(
              key: const ValueKey('tg-answers-stored'),
              children: [
                Icon(
                  Icons.phone_android,
                  size: 14,
                  color: theme.textTheme.bodySmall?.color,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tgAnswersStoredNotice,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_loadingTrack)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_gone)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Twin Galaxies no longer lists this track. Link another '
                  'track to plan evidence for it.',
                ),
              ),
            if (_step < _count)
              _question(context, evidenceQuestions[_step])
            else
              _review(context),
          ],
        ),
      ),
    );
  }
}

/// Shows whatever structure the planner returns, as plain sanitized text:
/// keys become headings, lists become bullets. Nothing is judged or added.
class _TgResultView {
  static const _skip = {'observedAt', 'source'};
  static const int _maxDepth = 5;

  static String _label(String key) {
    final spaced = key
        .replaceAll('_', ' ')
        .replaceAllMapped(
          RegExp(r'([a-z0-9])([A-Z])'),
          (m) => '${m[1]} ${m[2]}',
        )
        .toLowerCase()
        .trim();
    return spaced.isEmpty ? key : spaced[0].toUpperCase() + spaced.substring(1);
  }

  static String _scalar(Object? v) => switch (v) {
    null => '',
    bool b => b ? 'Yes' : 'No',
    String s => TgSanitize.toPlainText(s),
    _ => '$v',
  };

  static List<Widget> build(
    BuildContext context,
    Object? value, [
    int depth = 0,
  ]) {
    final theme = Theme.of(context);
    if (depth > _maxDepth) return const [];
    if (value is Map) {
      // Unwrap TG's usual {data: {...}} envelope.
      if (depth == 0 && value['data'] is Map) {
        return [
          ...build(context, value['data'], depth),
          for (final e in value.entries)
            if (e.key != 'data' && !_skip.contains(e.key))
              ..._entry(context, '${e.key}', e.value, depth),
        ];
      }
      return [
        for (final e in value.entries)
          if (!_skip.contains(e.key))
            ..._entry(context, '${e.key}', e.value, depth),
      ];
    }
    if (value is List) {
      return [
        for (final item in value)
          if (item is Map || item is List)
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: build(context, item, depth + 1),
              ),
            )
          else if (_scalar(item).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Text(
                '• ${_scalar(item)}',
                style: theme.textTheme.bodyMedium,
              ),
            ),
      ];
    }
    final s = _scalar(value);
    return s.isEmpty ? const [] : [Text(s, style: theme.textTheme.bodyMedium)];
  }

  static List<Widget> _entry(
    BuildContext context,
    String key,
    Object? value,
    int depth,
  ) {
    final theme = Theme.of(context);
    if (value == null || (value is List && value.isEmpty)) return const [];
    if (value is Map || value is List) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: Text(_label(key), style: theme.textTheme.titleSmall),
        ),
        ...build(context, value, depth + 1),
      ];
    }
    final s = _scalar(value);
    if (s.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${_label(key)}: ',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              TextSpan(text: s),
            ],
          ),
          style: theme.textTheme.bodyMedium,
        ),
      ),
    ];
  }
}
