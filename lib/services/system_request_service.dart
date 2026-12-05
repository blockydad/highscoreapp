import 'dart:convert';

import 'package:http/http.dart' as http;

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

/// "Request a new system": sends the request through a Formspree form,
/// which forwards it to the developer by email, so no address is ever shown
/// in the app. Every request is also kept on the phone, marked sent or not.
class SystemRequestService {
  SystemRequestService({Prefs? prefs, http.Client? client})
    : prefs = prefs ?? DevicePrefs(),
      _client = client ?? http.Client();

  final Prefs prefs;
  final http.Client _client;
  static const _key = 'system_requests';

  /// The Formspree form that receives requests.
  static final Uri endpoint = Uri.parse('https://formspree.io/f/moewqebj');

  static Map<String, String> formFor(SystemRequest r) => {
    '_subject': 'Attract Mode system request: ${r.name}',
    'system': r.name,
    if (r.details != null) 'details': r.details!,
    'requested': r.createdAt.toIso8601String(),
  };

  /// Keeps the request on the phone and sends it. Returns false when it
  /// couldn't be sent (no connection, or the form service refused it).
  Future<bool> send(SystemRequest r) async {
    await submit(r);
    try {
      final res = await _client
          .post(
            endpoint,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(formFor(r)),
          )
          .timeout(const Duration(seconds: 20));
      return res.statusCode >= 200 && res.statusCode < 300;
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
    await prefs.setString(_key, jsonEncode([for (final x in all) x.toJson()]));
  }
}
