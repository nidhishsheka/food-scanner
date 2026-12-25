import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../acquisition/benchmark.dart';
import 'benchmark_store.dart';

/// Records as JSON files, with their photos, in the app's private storage.
class FileBenchmarkStore implements BenchmarkStore {
  FileBenchmarkStore._(this._dir);

  static Future<FileBenchmarkStore> open() async {
    final dir = Directory(p.join(await getDatabasesPath(), 'benchmark'));
    await dir.create(recursive: true);
    return FileBenchmarkStore._(dir);
  }

  final Directory _dir;

  File get _flag => File(p.join(_dir.path, '.enabled'));
  Directory get _records => Directory(p.join(_dir.path, 'records'));
  Directory get _photos => Directory(p.join(_dir.path, 'photos'));

  @override
  Future<bool> enabled() => _flag.exists();

  @override
  Future<void> setEnabled(bool on) async {
    if (on) {
      await _flag.writeAsString('on');
    } else if (await _flag.exists()) {
      await _flag.delete();
    }
  }

  @override
  Future<void> save(
    BenchmarkRecord record, {
    Map<String, String> photoPaths = const {},
  }) async {
    await _records.create(recursive: true);
    await _photos.create(recursive: true);
    for (final e in photoPaths.entries) {
      final name = record.photos[e.key];
      final from = File(e.value);
      if (name == null || !await from.exists()) continue;
      await from.copy(p.join(_photos.path, name));
    }
    await File(
      p.join(_records.path, '${record.id}.json'),
    ).writeAsString(jsonEncode(record.toJson()));
  }

  Future<List<File>> _recordFiles() async {
    if (!await _records.exists()) return const [];
    return [
      await for (final f in _records.list())
        if (f is File && f.path.endsWith('.json')) f,
    ];
  }

  @override
  Future<int> count() async => (await _recordFiles()).length;

  @override
  Future<List<String>> exportFiles() async {
    final records = [
      for (final f in await _recordFiles()) jsonDecode(await f.readAsString()),
    ];
    if (records.isEmpty) return const [];
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final out = File(p.join(_dir.path, 'ipfb_${stamp}_${records.length}.json'));
    await out.writeAsString(const JsonEncoder.withIndent(' ').convert(records));
    return [
      out.path,
      if (await _photos.exists())
        await for (final f in _photos.list())
          if (f is File) f.path,
    ];
  }

  @override
  Future<void> clear() async {
    for (final d in [_records, _photos]) {
      if (await d.exists()) await d.delete(recursive: true);
    }
    await for (final f in _dir.list()) {
      if (f is File && p.basename(f.path).startsWith('ipfb_')) {
        await f.delete();
      }
    }
  }
}
