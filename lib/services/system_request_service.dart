import 'dart:convert';

import 'package:url_launcher/url_launcher.dart';

import 'prefs.dart';

/// A premium user's request to add a system the app doesn't list yet.
class SystemRequest {
  const SystemRequest({
    required this.name,
    this.details,
    required this.createdAt,
  });

  final String name;

  /// Optional: maker, years, region, anything that helps identify it.
  final String? details;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
        'name': name,
        if (details != null) 'details': details,
        'createdAt': createdAt.toIso8601String(),
      };

  static SystemRequest fromJson(Map<String, Object?> m) => SystemRequest(
        name: m['name'] as String,
        details: m['details'] as String?,
        createdAt: DateTime.parse(m['createdAt'] as String),
      );
}

/// "Request a new system": opens the user's email app with a request to the
/// developer filled in. A copy is kept on the phone too.
class SystemRequestService {
  SystemRequestService({Prefs? prefs, Future<bool> Function(Uri)? launcher})
      : prefs = prefs ?? DevicePrefs(),
        _launch = launcher ??
            ((uri) => launchUrl(uri, mode: LaunchMode.externalApplication));

  final Prefs prefs;
  final Future<bool> Function(Uri) _launch;
  static const _key = 'system_requests';

  /// Where requests go.
  static const String address = 'jk.lowery@yahoo.com';

  static Uri emailFor(SystemRequest r) => Uri(
        scheme: 'mailto',
        path: address,
        // Uri encodes spaces in a query as '+', which some mail apps show
        // literally, so build the query by hand with %20.
        query: [
          'subject=${Uri.encodeComponent('Attract Mode system request: ${r.name}')}',
          'body=${Uri.encodeComponent([
            'Please add this system to Attract Mode:',
            '',
            r.name,
            if (r.details != null) ...['', r.details!],
          ].join('\n'))}',
        ].join('&'),
      );

  /// Saves the request and opens the email app. Returns false when no email
  /// app could be opened.
  Future<bool> send(SystemRequest r) async {
    await submit(r);
    try {
      return await _launch(emailFor(r));
    } catch (_) {
      return false;
    }
  }

  Future<List<SystemRequest>> pending() async {
    final raw = await prefs.getString(_key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => SystemRequest.fromJson((e as Map).cast()))
        .toList();
  }

  Future<void> submit(SystemRequest r) async {
    final all = [...await pending(), r];
    await prefs.setString(
      _key,
      jsonEncode([for (final x in all) x.toJson()]),
    );
  }
}
