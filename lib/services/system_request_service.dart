import 'dart:convert';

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

/// Keeps "Request a new system" submissions. How they reach the developer
/// isn't decided yet, so for now each request is kept on the phone, queued
/// for sending once delivery is switched on.
class SystemRequestService {
  SystemRequestService({Prefs? prefs}) : prefs = prefs ?? DevicePrefs();

  final Prefs prefs;
  static const _key = 'system_requests';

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
