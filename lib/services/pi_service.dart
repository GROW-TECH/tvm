// lib/services/pi_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class PiService {
  final String baseUrl;
  PiService({String? baseUrl}) : baseUrl = baseUrl ?? 'http://192.168.29.27:5000';
  Uri _uri(String path) => Uri.parse('$baseUrl$path');
  static const List<String> availableTeas = [
    'lemon_tea',
    'ginger_tea',
    'masala_tea',
    'elaichi_tea',
    'green_tea',
    'black_tea',
  ];

  Future<Map<String, dynamic>> _postJson(String path, Map<String, dynamic> body, {Duration timeout = const Duration(seconds: 6)}) async {
    final uri = _uri(path);
    final resp = await http.post(uri, headers: {'Content-Type': 'application/json'}, body: jsonEncode(body)).timeout(timeout);
    Map<String, dynamic> parsed = {};
    try {
      parsed = jsonDecode(resp.body) as Map<String, dynamic>;
    } catch (e) {
      // leave parsed empty
    }
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return {'status': resp.statusCode, 'body': parsed, 'raw': resp.body};
    } else {
      return {'status': resp.statusCode, 'body': parsed, 'raw': resp.body};
    }
  }

  Future<Map<String, dynamic>> getStatus({Duration timeout = const Duration(seconds: 3)}) async {
    final uri = _uri('/status');
    final resp = await http.get(uri).timeout(timeout);
    if (resp.statusCode != 200) throw HttpException('Status failed: ${resp.statusCode}');
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  String? _mapToAvailableKey(String tryId, List<String> available) {
    final t = tryId.toLowerCase();
    // exact match
    for (final a in available) if (a.toLowerCase() == t) return a;
    // contains
    for (final a in available) if (a.toLowerCase().contains(t)) return a;
    // token match
    final tokens = t.split(RegExp(r'[\s_\-]+')).where((s) => s.isNotEmpty).toList();
    for (final a in available) {
      final al = a.toLowerCase();
      bool all = true;
      for (final tok in tokens) if (!al.contains(tok)) { all = false; break; }
      if (all) return a;
    }
    return null;
  }

  /// Send single start_cycle and return server response map. Will attempt a mapping retry if server returns available_teas.
  Future<Map<String, dynamic>> startCycleWithConfirm(String teaId, {Duration timeout = const Duration(seconds: 6)}) async {
    final uri = _uri('/start_cycle');
    try {
      final body = jsonEncode({'tea': teaId});
      final resp = await http.post(uri, headers: {'Content-Type': 'application/json'}, body: body).timeout(timeout);

      if (resp.statusCode == 200) {
        // accepted
        final parsed = jsonDecode(resp.body) as Map<String, dynamic>;
        return {'ok': true, 'status': 200, 'resp': parsed};
      }

      // 400 -> try mapping if available_teas present
      if (resp.statusCode == 400) {
        Map<String, dynamic>? parsed;
        try { parsed = jsonDecode(resp.body) as Map<String, dynamic>; } catch (e) { parsed = null; }
        if (parsed != null && parsed.containsKey('available_teas')) {
          final at = parsed['available_teas'];
          if (at is Iterable) {
            final available = at.map((e) => e.toString()).toList();
            final mapped = _mapToAvailableKey(teaId, available);
            if (mapped != null && mapped != teaId) {
              // retry once
              final resp2 = await http.post(uri, headers: {'Content-Type': 'application/json'}, body: jsonEncode({'tea': mapped})).timeout(timeout);
              if (resp2.statusCode == 200) {
                final parsed2 = jsonDecode(resp2.body) as Map<String, dynamic>;
                return {'ok': true, 'status': 200, 'resp': parsed2, 'mapped': mapped};
              } else {
                return {'ok': false, 'status': resp2.statusCode, 'raw': resp2.body};
              }
            } else {
              return {'ok': false, 'status': 400, 'reason': 'tea id not recognized', 'available': available};
            }
          }
        }
        return {'ok': false, 'status': 400, 'raw': resp.body};
      }

      // other HTTP error
      return {'ok': false, 'status': resp.statusCode, 'raw': resp.body};
    } on SocketException catch (e) {
      return {'ok': false, 'error': 'network', 'message': e.toString()};
    } on Exception catch (e) {
      return {'ok': false, 'error': 'exception', 'message': e.toString()};
    }
  }

  /// Enqueue qty cycles sequentially with small delay. Returns number successfully enqueued.
  Future<int> startCycleMultipleWithConfirm(String teaId, int qty, {Duration perCallTimeout = const Duration(seconds: 6), Duration delayBetween = const Duration(milliseconds: 250)}) async {
    if (qty <= 0) return 0;
    int success = 0;
    for (int i = 0; i < qty; i++) {
      final r = await startCycleWithConfirm(teaId, timeout: perCallTimeout);
      if (r['ok'] == true) {
        success++;
      } else {
        // stop on first failure (you can change to continue)
        if (kDebugMode) print('startCycleMultipleWithConfirm: failed at $i -> $r');
        break;
      }
      await Future.delayed(delayBetween);
    }
    return success;
  }

  /// Best-effort: after enqueue we poll /status until pouring becomes true or timeout
  Future<bool> waitForPourStart({Duration timeout = const Duration(seconds: 8), Duration pollInterval = const Duration(seconds: 1)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      try {
        final st = await getStatus();
        if (st.containsKey('pouring') && st['pouring'] == true) return true;
      } catch (e) {
        // ignore and retry
      }
      await Future.delayed(pollInterval);
    }
    return false;
  }

  Future postJson(String s, Map<String, Object> map) async {}
}
