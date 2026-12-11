import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show parseHttpDate;

/// Something went wrong talking to Twin Galaxies. [message] is shown to the
/// player as-is, so it is plain and short.
class TgException implements Exception {
  const TgException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// A tool answered with an error about the request itself (for example
/// answers that contradict each other). [detail] is TG's full text.
class TgToolError extends TgException {
  const TgToolError(super.message, {required this.detail});
  final String detail;

  /// TG's error code, such as "inconsistent_evidence_inputs", when the
  /// detail carries one.
  String? get code =>
      RegExp(r'"code"\s*:\s*"([A-Za-z0-9_]+)"').firstMatch(detail)?.group(1);
}

/// Twin Galaxies asked us to slow down (or our own limit would be passed).
/// Nothing is retried automatically before [retryAfter] has passed.
class TgRateLimited extends TgException {
  TgRateLimited(this.retryAfter)
    : super(
        'Twin Galaxies is busy. Try again in '
        '${_human(retryAfter)}.',
      );
  final Duration retryAfter;

  static String _human(Duration d) {
    final s = d.inSeconds < 1 ? 1 : d.inSeconds;
    if (s < 90) return '$s second${s == 1 ? '' : 's'}';
    final m = (s / 60).ceil();
    return '$m minute${m == 1 ? '' : 's'}';
  }
}

/// A minimal client for Twin Galaxies' public MCP endpoint (Streamable
/// HTTP, JSON-RPC). It only ever calls the tools TG approved for this app
/// ([allowedTools]), as plain native HTTPS requests: no WebView, no browser, no Origin
/// header, no account.
///
/// Requests only go out when the player taps something. Even so, the client
/// keeps itself well under TG's 30 requests a minute, and honours any 429 /
/// Retry-After for every later call.
class TgClient {
  TgClient({http.Client? httpClient, DateTime Function()? clock, Uri? endpoint})
    : _http = httpClient ?? http.Client(),
      _now = clock ?? DateTime.now,
      endpoint = endpoint ?? Uri.parse('https://api.twingalaxies.com/v2/mcp');

  static const allowedTools = {
    'tg_record_search_games_v1',
    'tg_record_list_tracks_v1',
    'tg_plan_recording_evidence',
  };

  /// Our own ceiling, below TG's 30 a minute.
  static const int maxRequestsPerMinute = 20;
  static const Duration timeout = Duration(seconds: 20);
  static const String protocolVersion = '2025-06-18';

  final Uri endpoint;
  final http.Client _http;
  final DateTime Function() _now;

  final List<DateTime> _sent = [];
  DateTime? _blockedUntil;
  bool _initialized = false;
  String? _sessionId;
  String _negotiatedVersion = protocolVersion;
  int _nextId = 1;

  /// When TG (or our own limit) next allows a request, if it's later.
  Duration? get waitRemaining {
    final until = _blockedUntil;
    if (until == null) return null;
    final left = until.difference(_now());
    return left.isNegative ? null : left;
  }

  /// Calls [tool] and returns its structured result.
  Future<Map<String, Object?>> callTool(
    String tool,
    Map<String, Object?> arguments,
  ) async {
    if (!allowedTools.contains(tool)) {
      throw ArgumentError('Tool not approved for this app: $tool');
    }
    await _ensureInitialized();
    final res = await _rpc('tools/call', {
      'name': tool,
      'arguments': arguments,
    });
    final result = res['result'];
    if (result is! Map) {
      throw const TgException('Twin Galaxies sent an unexpected reply.');
    }
    final r = result.cast<String, Object?>();
    if (r['isError'] == true) {
      final text = _firstText(r);
      throw TgToolError(
        text == null || text.isEmpty
            ? 'Twin Galaxies could not answer that request.'
            : 'Twin Galaxies: ${_short(text)}',
        detail: text ?? '',
      );
    }
    final structured = r['structuredContent'];
    if (structured is Map) return structured.cast<String, Object?>();
    final text = _firstText(r);
    if (text != null) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) return decoded.cast<String, Object?>();
      } on FormatException {
        // Falls through.
      }
    }
    throw const TgException('Twin Galaxies sent an unexpected reply.');
  }

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    final res = await _rpc('initialize', {
      'protocolVersion': protocolVersion,
      'capabilities': <String, Object?>{},
      'clientInfo': {'name': 'attract-mode', 'version': '1.0'},
    });
    final v = (res['result'] as Map?)?['protocolVersion'];
    if (v is String && v.isNotEmpty) _negotiatedVersion = v;
    _initialized = true;
    // A notification has no reply worth waiting on; failures don't matter.
    try {
      await _post({
        'jsonrpc': '2.0',
        'method': 'notifications/initialized',
      }, expectReply: false);
    } on TgRateLimited {
      rethrow;
    } catch (_) {}
  }

  Future<Map<String, Object?>> _rpc(
    String method,
    Map<String, Object?> params,
  ) async {
    final id = _nextId++;
    final reply = await _post(
      {'jsonrpc': '2.0', 'id': id, 'method': method, 'params': params},
      expectReply: true,
      id: id,
    );
    final error = reply['error'];
    if (error is Map) {
      if (method != 'initialize') _initialized = false;
      throw TgException(
        'Twin Galaxies: ${_short('${error['message'] ?? 'request failed'}')}',
      );
    }
    return reply;
  }

  void _checkBudget() {
    final now = _now();
    final wait = waitRemaining;
    if (wait != null) throw TgRateLimited(wait);
    _sent.removeWhere((t) => now.difference(t) >= const Duration(minutes: 1));
    if (_sent.length >= maxRequestsPerMinute) {
      final left = const Duration(minutes: 1) - now.difference(_sent.first);
      throw TgRateLimited(left);
    }
    _sent.add(now);
  }

  Future<Map<String, Object?>> _post(
    Map<String, Object?> body, {
    required bool expectReply,
    int? id,
  }) async {
    _checkBudget();
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json, text/event-stream',
      'User-Agent': 'AttractMode/1.0 (Flutter; native)',
      if (_initialized) 'MCP-Protocol-Version': _negotiatedVersion,
      'Mcp-Session-Id': ?_sessionId,
    };
    http.Response resp;
    try {
      resp = await _http
          .post(endpoint, headers: headers, body: jsonEncode(body))
          .timeout(timeout);
    } on TimeoutException {
      throw const TgException("Twin Galaxies didn't answer. Try again later.");
    } catch (_) {
      throw const TgException(
        "Couldn't reach Twin Galaxies. Check your connection.",
      );
    }
    final session = resp.headers['mcp-session-id'];
    if (session != null && session.isNotEmpty) _sessionId = session;

    if (resp.statusCode == 429 || resp.statusCode == 503) {
      final wait =
          parseRetryAfter(resp.headers['retry-after'], _now()) ??
          const Duration(seconds: 60);
      _blockedUntil = _now().add(wait);
      throw TgRateLimited(wait);
    }
    if (resp.statusCode == 404 && _sessionId != null) {
      // The server forgot our session: start over next time.
      _sessionId = null;
      _initialized = false;
    }
    if (!expectReply) {
      return const {};
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw TgException(
        'Twin Galaxies returned an error (${resp.statusCode}). Try again later.',
      );
    }
    final type = resp.headers['content-type'] ?? '';
    final text = utf8.decode(resp.bodyBytes, allowMalformed: true);
    final message = type.contains('text/event-stream')
        ? _fromEventStream(text, id)
        : _decodeMap(text);
    if (message == null) {
      throw const TgException('Twin Galaxies sent an unexpected reply.');
    }
    return message;
  }

  /// Picks the JSON-RPC reply with [id] out of a server-sent event stream.
  static Map<String, Object?>? _fromEventStream(String text, int? id) {
    final events = <String>[];
    final buf = StringBuffer();
    for (final line in const LineSplitter().convert(text)) {
      if (line.isEmpty) {
        if (buf.isNotEmpty) events.add(buf.toString());
        buf.clear();
      } else if (line.startsWith('data:')) {
        if (buf.isNotEmpty) buf.write('\n');
        buf.write(line.substring(5).trimLeft());
      }
    }
    if (buf.isNotEmpty) events.add(buf.toString());
    for (final e in events) {
      final m = _decodeMap(e);
      if (m != null && (id == null || m['id'] == id)) return m;
    }
    return null;
  }

  static Map<String, Object?>? _decodeMap(String text) {
    try {
      final d = jsonDecode(text);
      return d is Map ? d.cast<String, Object?>() : null;
    } on FormatException {
      return null;
    }
  }

  static String? _firstText(Map<String, Object?> result) {
    final content = result['content'];
    if (content is! List) return null;
    for (final c in content) {
      if (c is Map && c['type'] == 'text' && c['text'] is String) {
        return c['text'] as String;
      }
    }
    return null;
  }

  static String _short(String s) {
    final one = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return one.length > 160 ? '${one.substring(0, 157)}…' : one;
  }

  /// Retry-After is either seconds or an HTTP date.
  static Duration? parseRetryAfter(String? value, DateTime now) {
    if (value == null) return null;
    final v = value.trim();
    final secs = int.tryParse(v);
    if (secs != null) return Duration(seconds: secs.clamp(1, 3600));
    try {
      final when = parseHttpDate(v);
      final d = when.difference(now);
      if (d.isNegative) return const Duration(seconds: 1);
      return d > const Duration(hours: 1) ? const Duration(hours: 1) : d;
    } catch (_) {
      return null;
    }
  }
}
