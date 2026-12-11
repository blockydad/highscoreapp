import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models.dart';
import '../../services/twin_galaxies/tg_client.dart';
import '../../services/twin_galaxies/tg_models.dart';
import '../../services/twin_galaxies/tg_sanitize.dart';
import '../../services/twin_galaxies/twin_galaxies_service.dart';
import '../../store.dart';
import '../premium.dart';
import 'tg_evidence_screen.dart';

Future<void> openTgPage(BuildContext context, String url) async {
  final ok = await launchUrl(
    Uri.parse(url),
    mode: LaunchMode.externalApplication,
  );
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text("Couldn't open $url")));
  }
}

/// The required attribution, as a link to the Twin Galaxies page.
class TgAttribution extends StatelessWidget {
  const TgAttribution({super.key, required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return InkWell(
      key: const ValueKey('tg-attribution'),
      onTap: () => openTgPage(context, url),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tgAttribution,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: color,
                  decoration: TextDecoration.underline,
                  decorationColor: color,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.open_in_new, size: 16, color: color),
          ],
        ),
      ),
    );
  }
}

/// "Personal journal entry" label for scores on a linked game.
class TgJournalNotice extends StatelessWidget {
  const TgJournalNotice({super.key, this.dense = false});
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Row(
      key: const ValueKey('tg-journal-notice'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.menu_book_outlined,
          size: dense ? 14 : 16,
          color: style?.color,
        ),
        const SizedBox(width: 6),
        Expanded(child: Text(tgJournalNotice, style: style)),
      ],
    );
  }
}

/// The Twin Galaxies box on a game's screen: a button to find the track
/// (Premium), or the linked track with its rules.
class TgGameSection extends StatelessWidget {
  const TgGameSection({
    super.key,
    required this.store,
    required this.game,
    required this.system,
    required this.link,
    required this.onChanged,
    this.collapsed = false,
    this.onCollapsedChanged,
  });

  /// Prefs key for whether a game's track card is folded away.
  static String collapsedKey(int gameId) => 'tg_card_collapsed_$gameId';

  final AppStore store;
  final Game game;
  final RetroSystem? system;
  final TgLink? link;
  final VoidCallback onChanged;

  /// Folded down to one line, so the score history gets the room.
  final bool collapsed;
  final ValueChanged<bool>? onCollapsedChanged;

  Future<void> _find(BuildContext context) async {
    if (!await requirePremium(context, store, PremiumFeature.twinGalaxies)) {
      return;
    }
    if (!context.mounted) return;
    final linked = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TgLinkScreen(store: store, game: game, system: system),
      ),
    );
    if (linked == true) {
      // A newly linked track shows open; the player can fold it away.
      await store.prefs.setString(collapsedKey(game.id), null);
      onCollapsedChanged?.call(false);
      onChanged();
    }
  }

  Future<void> _rules(BuildContext context) async {
    if (!await requirePremium(context, store, PremiumFeature.twinGalaxies)) {
      return;
    }
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TgRulesScreen(store: store, link: link!),
      ),
    );
  }

  Future<void> _unlink(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unlink this track?'),
        content: const Text(
          'The game and its scores stay as they are. You can link a track '
          'again any time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Unlink'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await store.twinGalaxies.unlink(game.id);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l = link;
    if (l == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const ValueKey('tg-find'),
            icon: Icon(store.isPremium ? Icons.rule : Icons.lock, size: 18),
            label: const Text('Find on Twin Galaxies'),
            onPressed: () => _find(context),
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Card(
          key: const ValueKey('tg-linked-collapsed'),
          margin: EdgeInsets.zero,
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.rule),
            title: Text(
              l.trackTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: const Text(
              'Journal entries, not verified by Twin Galaxies',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.expand_more),
            onTap: () => onCollapsedChanged?.call(false),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Card(
        key: const ValueKey('tg-linked'),
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Twin Galaxies track',
                          style: theme.textTheme.labelSmall,
                        ),
                        Text(l.trackTitle, style: theme.textTheme.titleSmall),
                        if (l.platformName.isNotEmpty)
                          Text(
                            l.platformName,
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  if (onCollapsedChanged != null)
                    IconButton(
                      key: const ValueKey('tg-collapse'),
                      tooltip: 'Collapse',
                      icon: const Icon(Icons.expand_less),
                      onPressed: () => onCollapsedChanged!(true),
                    ),
                  PopupMenuButton<String>(
                    key: const ValueKey('tg-menu'),
                    onSelected: (v) {
                      if (v == 'change') _find(context);
                      if (v == 'unlink') _unlink(context);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'change',
                        child: Text('Change track'),
                      ),
                      PopupMenuItem(value: 'unlink', child: Text('Unlink')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FilledButton.tonalIcon(
                      key: const ValueKey('tg-rules'),
                      icon: Icon(
                        store.isPremium ? Icons.rule : Icons.lock,
                        size: 18,
                      ),
                      label: const Text('Current public rules'),
                      onPressed: () => _rules(context),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      key: const ValueKey('tg-evidence'),
                      icon: Icon(
                        store.isPremium
                            ? Icons.fact_check_outlined
                            : Icons.lock,
                        size: 18,
                      ),
                      label: const Text('Evidence planning guidance'),
                      onPressed: () => openEvidencePlanner(context, store, l),
                    ),
                    const SizedBox(height: 8),
                    const TgJournalNotice(),
                    TgAttribution(url: l.pageUrl),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _errorBox(BuildContext context, Object error, VoidCallback? retry) {
  final msg = error is TgException ? error.message : 'Something went wrong.';
  return Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(msg, textAlign: TextAlign.center),
        if (retry != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(onPressed: retry, child: const Text('Try again')),
        ],
      ],
    ),
  );
}

/// Find the game on Twin Galaxies, then pick one of its tracks.
class TgLinkScreen extends StatefulWidget {
  const TgLinkScreen({
    super.key,
    required this.store,
    required this.game,
    required this.system,
  });

  final AppStore store;
  final Game game;
  final RetroSystem? system;

  @override
  State<TgLinkScreen> createState() => _TgLinkScreenState();
}

class _TgLinkScreenState extends State<TgLinkScreen> {
  late final TextEditingController _query = TextEditingController(
    text: widget.game.name,
  );
  late bool _onlyPlatform = _platformId != null;
  final List<TgGameMatch> _results = [];
  int? _nextPage;
  bool _limitReached = false;
  bool _busy = false;
  bool _searched = false;
  Object? _error;
  String? _coverage;

  int? get _platformId =>
      TwinGalaxiesService.knownPlatforms[widget.system?.seedKey];

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search({bool more = false}) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final page = await widget.store.twinGalaxies.searchGames(
        _query.text,
        platformId: _onlyPlatform ? _platformId : null,
        page: more ? (_nextPage ?? 1) : 1,
      );
      if (!mounted) return;
      setState(() {
        if (!more) _results.clear();
        _results.addAll(page.items);
        _nextPage = page.nextPage;
        _limitReached = page.pageLimitReached;
        _coverage = page.coverage;
        _searched = true;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick(TgGameMatch m) async {
    final linked = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TgTrackPickScreen(
          store: widget.store,
          gameId: widget.game.id,
          match: m,
        ),
      ),
    );
    if (linked == true && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final sys = widget.system;
    return Scaffold(
      appBar: AppBar(title: const Text('Find on Twin Galaxies')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Search Twin Galaxies for this game, then pick the track that '
              'matches how you play. Nothing is sent until you tap Search.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('tg-query'),
              controller: _query,
              maxLength: 80,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: const InputDecoration(
                labelText: 'Game name',
                border: OutlineInputBorder(),
                counterText: '',
              ),
            ),
            if (_platformId != null && sys != null)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _onlyPlatform,
                onChanged: (v) => setState(() => _onlyPlatform = v ?? false),
                title: Text('Only ${sys.name}'),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const ValueKey('tg-search'),
              onPressed: _busy ? null : () => _search(),
              icon: const Icon(Icons.search),
              label: const Text('Search'),
            ),
            const SizedBox(height: 12),
            if (_error != null) _errorBox(context, _error!, () => _search()),
            if (_searched && _results.isEmpty && _error == null)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'No matches. Try a shorter name or another spelling.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final m in _results)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(m.gameName),
                subtitle: Text(m.platformName),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pick(m),
              ),
            if (_nextPage != null)
              Center(
                child: TextButton(
                  onPressed: _busy ? null : () => _search(more: true),
                  child: const Text('Show more results'),
                ),
              ),
            if (_limitReached)
              Text(
                'Twin Galaxies has more matches than it lists here. Try a '
                'more specific name.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_searched && _coverage != null && _coverage!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(_coverage!, style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

/// The tracks for one game and platform. Tapping one shows its rules with a
/// button to link it.
class TgTrackPickScreen extends StatefulWidget {
  const TgTrackPickScreen({
    super.key,
    required this.store,
    required this.gameId,
    required this.match,
  });

  final AppStore store;
  final int gameId;
  final TgGameMatch match;

  @override
  State<TgTrackPickScreen> createState() => _TgTrackPickScreenState();
}

class _TgTrackPickScreenState extends State<TgTrackPickScreen> {
  final List<TgTrack> _tracks = [];
  int? _nextPage = 1;
  bool _limitReached = false;
  bool _busy = false;
  Object? _error;
  DateTime? _fetchedAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final page = _nextPage;
    if (_busy || page == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final m = widget.match;
      final res = await widget.store.twinGalaxies.listTracks(
        gameId: m.gameId,
        platformId: m.platformId,
        gameSlug: m.gameSlug,
        platformSlug: m.platformSlug,
        page: page,
      );
      if (!mounted) return;
      setState(() {
        _tracks.addAll(res.value.items);
        final next = res.value.nextPage;
        _nextPage = (next != null && next > page) ? next : null;
        _limitReached = res.value.pageLimitReached;
        _fetchedAt ??= res.fetchedAt;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(TgTrack t) async {
    final linked = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TgRulesScreen.preview(
          store: widget.store,
          track: t,
          fetchedAt: _fetchedAt ?? DateTime.now(),
          onLink: () =>
              widget.store.twinGalaxies.link(widget.gameId, widget.match, t),
        ),
      ),
    );
    if (linked == true && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.match;
    return Scaffold(
      appBar: AppBar(title: const Text('Pick a track')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(m.gameName, style: Theme.of(context).textTheme.titleLarge),
            Text(m.platformName),
            const SizedBox(height: 12),
            for (final t in _tracks)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t.title),
                subtitle: Text(
                  [
                    if (t.direction == 'lower')
                      'Lower wins'
                    else if (t.direction == 'higher')
                      'Higher wins',
                    if (t.acceptsNewScores == false) 'Not taking new scores',
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(t),
              ),
            if (_error != null) _errorBox(context, _error!, _load),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_nextPage != null && _error == null)
              Center(
                child: TextButton(
                  onPressed: _load,
                  child: const Text('Show more tracks'),
                ),
              ),
            if (!_busy &&
                _error == null &&
                _tracks.isEmpty &&
                _nextPage == null)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Twin Galaxies lists no public tracks for this game here. '
                  'Check its page on Twin Galaxies.',
                  textAlign: TextAlign.center,
                ),
              ),
            if (_limitReached)
              Text(
                'Twin Galaxies has more tracks than it lists here. See the '
                'full list on Twin Galaxies.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 8),
            TgAttribution(url: m.pageUrl),
          ],
        ),
      ),
    );
  }
}

/// A track's current public rules, word for word (as sanitized plain text).
/// Opened for a linked track, or as a preview while picking one.
class TgRulesScreen extends StatefulWidget {
  const TgRulesScreen({
    super.key,
    required this.store,
    required TgLink this.link,
  }) : track = null,
       fetchedAt = null,
       onLink = null;

  const TgRulesScreen.preview({
    super.key,
    required this.store,
    required TgTrack this.track,
    required DateTime this.fetchedAt,
    required Future<void> Function() this.onLink,
  }) : link = null;

  final AppStore store;
  final TgLink? link;
  final TgTrack? track;
  final DateTime? fetchedAt;
  final Future<void> Function()? onLink;

  @override
  State<TgRulesScreen> createState() => _TgRulesScreenState();
}

class _TgRulesScreenState extends State<TgRulesScreen> {
  TgTrack? _track;
  DateTime? _fetchedAt;
  bool _busy = false;
  bool _gone = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _track = widget.track;
    _fetchedAt = widget.fetchedAt;
    if (widget.link != null) _load();
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await widget.store.twinGalaxies.rulesFor(
        widget.link!,
        refresh: refresh,
      );
      if (!mounted) return;
      setState(() {
        _gone = res == null;
        _track = res?.value;
        _fetchedAt = res?.fetchedAt;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _linkIt() async {
    setState(() => _busy = true);
    await widget.onLink!();
    if (mounted) Navigator.of(context).pop(true);
  }

  String get _url => _track?.pageUrl ?? widget.link!.pageUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = _track;
    final sections = t == null
        ? const <(String, String)>[]
        : [
            ('Track rules', TgSanitize.toPlainText(t.rulesTrack)),
            ('Additional rules', TgSanitize.toPlainText(t.rulesAdditional)),
            ('Platform rules', TgSanitize.toPlainText(t.rulesPlatform)),
          ].where((s) => s.$2.isNotEmpty).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Current public rules'),
        actions: [
          if (widget.link != null)
            IconButton(
              tooltip: 'Reload from Twin Galaxies',
              icon: const Icon(Icons.refresh),
              onPressed: _busy ? null : () => _load(refresh: true),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              t?.title ?? widget.link!.trackTitle,
              style: theme.textTheme.titleLarge,
            ),
            if (widget.link?.platformName.isNotEmpty ?? false)
              Text(widget.link!.platformName),
            const SizedBox(height: 12),
            if (_busy && t == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_error != null)
              _errorBox(context, _error!, widget.link == null ? null : _load),
            if (_gone)
              const Text(
                'Twin Galaxies no longer lists this track. Check its page on '
                'Twin Galaxies, or link another track.',
              ),
            if (t != null) ...[
              if (!t.isComplete)
                Card(
                  key: const ValueKey('tg-incomplete'),
                  color: theme.colorScheme.errorContainer,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Twin Galaxies marked part of these rules as cut off or '
                      'unavailable (${[...t.incompleteFields, ...t.missingRuleFields].join(', ')}). '
                      'What is shown here is not the complete rules. Read the '
                      'full rules on Twin Galaxies.',
                      style: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              if (sections.isEmpty)
                const Text('Twin Galaxies lists no rules text for this track.'),
              for (final (label, text) in sections) ...[
                Text(label, style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                SelectableText(text, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 16),
              ],
              if (t.acceptsNewScores == false)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Twin Galaxies lists this track as not taking new scores.',
                  ),
                ),
            ],
            const Divider(),
            Text(
              'These are the current public rules as Twin Galaxies lists them'
              '${_fetchedAt != null ? ' (checked ${DateFormat.yMMMd().add_jm().format(_fetchedAt!)})' : ''}. '
              'Rules may change: confirm them on Twin Galaxies before making a '
              'formal submission.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            const TgJournalNotice(),
            const SizedBox(height: 4),
            TgAttribution(url: _url),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open on Twin Galaxies'),
              onPressed: () => openTgPage(context, _url),
            ),
            if (widget.link != null && t != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Evidence planning guidance'),
                onPressed: () => openEvidencePlanner(
                  context,
                  widget.store,
                  widget.link!,
                  track: t,
                ),
              ),
            ],
            if (widget.onLink != null) ...[
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const ValueKey('tg-link-this'),
                icon: const Icon(Icons.link),
                label: const Text('Link this track to my game'),
                onPressed: _busy ? null : _linkIt,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
