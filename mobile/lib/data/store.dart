import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'money.dart';

abstract class Store {
  Future<Profile?> profile();
  Future<void> saveProfile(Profile p);
  Future<List<Farm>> farms();
  Future<void> addFarm(Farm f);
  Future<void> updateFarm(Farm f);
  Future<void> removeFarm(String id);
  Future<List<FarmTask>> tasks(String farmId);
  Future<void> addTask(FarmTask t);
  Future<void> setDone(String id, bool done);
  Future<void> removeTask(String id);
  Future<List<Entry>> entries(String farmId);
  Future<void> saveEntry(Entry e);
  Future<void> removeEntry(String id);
  Future<String> export();
  Future<void> deleteEverything();
}

/// Talks to the FastAPI backend.
class ApiStore implements Store {
  ApiStore(this.base, this.token, {http.Client? client})
      : _http = client ?? http.Client();

  final String base;
  final String? Function() token;
  final http.Client _http;

  Future<dynamic> _send(String method, String path,
      {Object? body,
      bool allow404 = false,
      Duration limit = const Duration(seconds: 20)}) async {
    final request = http.Request(method, Uri.parse('$base$path'))
      ..headers['Authorization'] = 'Bearer ${token()}';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final res = await http.Response.fromStream(
            await _http.send(request).timeout(limit))
        .timeout(limit);
    if (res.statusCode == 404 && allow404) return null;
    if (res.statusCode >= 300) throw Exception('HTTP ${res.statusCode}');
    return res.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
  }

  /// Asks the assistant. The long wait covers the GPU starting up.
  Future<String> ask(
      List<Map<String, String>> messages, String language) async {
    final j = await _send('POST', '/v1/ai/chat',
        body: {'messages': messages, 'language': language},
        limit: const Duration(minutes: 8));
    final sources = [
      for (final s in j['sources'] as List) '• ${s['title']} (${s['source']})'
    ];
    return [j['reply'] as String, if (sources.isNotEmpty) '', ...sources]
        .join('\n');
  }

  @override
  Future<Profile?> profile() async {
    final j = await _send('GET', '/v1/profile', allow404: true);
    return j == null ? null : Profile.fromJson(j as Map<String, dynamic>);
  }

  @override
  Future<void> saveProfile(Profile p) async =>
      _send('PUT', '/v1/profile', body: p.toJson());

  @override
  Future<List<Farm>> farms() async {
    final j = await _send('GET', '/v1/farms?limit=100');
    return [for (final f in j['items'] as List) Farm.fromJson(f)];
  }

  @override
  Future<void> addFarm(Farm f) async =>
      _send('POST', '/v1/farms', body: {'id': f.id, ...f.toJson()});

  @override
  Future<void> updateFarm(Farm f) async =>
      _send('PUT', '/v1/farms/${f.id}', body: f.toJson());

  @override
  Future<void> removeFarm(String id) async => _send('DELETE', '/v1/farms/$id');

  @override
  Future<List<FarmTask>> tasks(String farmId) async {
    final j = await _send('GET', '/v1/tasks?farm_id=$farmId&limit=500');
    return [for (final t in j['items'] as List) FarmTask.fromJson(t)];
  }

  @override
  Future<void> addTask(FarmTask t) async =>
      _send('POST', '/v1/tasks', body: t.toJson()..remove('done'));

  @override
  Future<void> setDone(String id, bool done) async =>
      _send('PATCH', '/v1/tasks/$id', body: {'done': done});

  @override
  Future<void> removeTask(String id) async => _send('DELETE', '/v1/tasks/$id');

  @override
  Future<List<Entry>> entries(String farmId) async {
    final j = await _send('GET', '/v1/entries?farm_id=$farmId&limit=1000');
    return [for (final e in j['items'] as List) Entry.fromJson(e)];
  }

  @override
  Future<void> saveEntry(Entry e) async =>
      _send('PUT', '/v1/entries/${e.id}', body: e.toJson());

  @override
  Future<void> removeEntry(String id) async =>
      _send('DELETE', '/v1/entries/$id');

  @override
  Future<String> export() async =>
      jsonEncode(await _send('GET', '/v1/export'));

  @override
  Future<void> deleteEverything() async => _send('DELETE', '/v1/account');
}

/// Saves on the phone. Used when no server is configured.
class LocalStore implements Store {
  static const _key = 'valanji_data';

  Future<Map<String, dynamic>> _read() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    final data = raw == null
        ? <String, dynamic>{}
        : jsonDecode(raw) as Map<String, dynamic>;
    data.putIfAbsent('farms', () => <dynamic>[]);
    data.putIfAbsent('tasks', () => <dynamic>[]);
    data.putIfAbsent('entries', () => <dynamic>[]);
    return data;
  }

  Future<void> _write(void Function(Map<String, dynamic>) change) async {
    final data = await _read();
    change(data);
    final ok = await (await SharedPreferences.getInstance())
        .setString(_key, jsonEncode(data));
    if (!ok) throw Exception('Could not save');
  }

  @override
  Future<Profile?> profile() async {
    final p = (await _read())['profile'];
    return p == null ? null : Profile.fromJson(p as Map<String, dynamic>);
  }

  @override
  Future<void> saveProfile(Profile p) =>
      _write((d) => d['profile'] = p.toJson());

  @override
  Future<List<Farm>> farms() async =>
      [for (final f in (await _read())['farms'] as List) Farm.fromJson(f)];

  @override
  Future<void> addFarm(Farm f) => _write((d) {
        final list = d['farms'] as List;
        if (!list.any((x) => x['id'] == f.id)) {
          list.add({'id': f.id, ...f.toJson()});
        }
      });

  @override
  Future<void> updateFarm(Farm f) => _write((d) {
        final list = d['farms'] as List;
        final i = list.indexWhere((x) => x['id'] == f.id);
        if (i >= 0) list[i] = {'id': f.id, ...f.toJson()};
      });

  @override
  Future<void> removeFarm(String id) => _write((d) {
        (d['farms'] as List).removeWhere((x) => x['id'] == id);
        (d['tasks'] as List).removeWhere((x) => x['farm_id'] == id);
        (d['entries'] as List).removeWhere((x) => x['farm_id'] == id);
      });

  @override
  Future<List<FarmTask>> tasks(String farmId) async => [
        for (final t in (await _read())['tasks'] as List)
          if (t['farm_id'] == farmId) FarmTask.fromJson(t),
      ]..sort((a, b) => a.due.compareTo(b.due));

  @override
  Future<void> addTask(FarmTask t) =>
      _write((d) => (d['tasks'] as List).add(t.toJson()));

  @override
  Future<void> setDone(String id, bool done) => _write((d) {
        for (final t in d['tasks'] as List) {
          if (t['id'] == id) t['done'] = done;
        }
      });

  @override
  Future<void> removeTask(String id) => _write(
      (d) => (d['tasks'] as List).removeWhere((x) => x['id'] == id));

  @override
  Future<List<Entry>> entries(String farmId) async => [
        for (final e in (await _read())['entries'] as List)
          if (e['farm_id'] == farmId) Entry.fromJson(e),
      ]..sort((a, b) => b.date.compareTo(a.date));

  @override
  Future<void> saveEntry(Entry e) => _write((d) {
        final list = d['entries'] as List;
        list.removeWhere((x) => x['id'] == e.id);
        list.add({'id': e.id, ...e.toJson()});
      });

  @override
  Future<void> removeEntry(String id) => _write(
      (d) => (d['entries'] as List).removeWhere((x) => x['id'] == id));

  @override
  Future<String> export() async => jsonEncode(await _read());

  @override
  Future<void> deleteEverything() async {
    await (await SharedPreferences.getInstance()).remove(_key);
  }
}
