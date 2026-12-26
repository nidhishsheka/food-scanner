import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../health/plan.dart';

abstract interface class PlanStore {
  Future<Plan> load();
  Future<void> save(Plan plan);
  Future<void> erase();
}

class PrivatePlanStore implements PlanStore {
  static const _key = 'private_plan_v1';
  static const _storage = FlutterSecureStorage();
  @override
  Future<Plan> load() async {
    final text = await _storage.read(key: _key);
    return text == null
        ? Plan()
        : Plan.read(jsonDecode(text) as Map<String, dynamic>);
  }

  @override
  Future<void> save(Plan plan) =>
      _storage.write(key: _key, value: jsonEncode(plan));
  @override
  Future<void> erase() => _storage.delete(key: _key);
}

/// Browser and desktop previews discard this data when the app reloads.
class SessionPlanStore implements PlanStore {
  String? _data;
  @override
  Future<void> erase() async {
    _data = null;
  }

  @override
  Future<void> save(Plan plan) async {
    _data = jsonEncode(plan);
  }

  @override
  Future<Plan> load() async => _data == null
      ? Plan()
      : Plan.read(jsonDecode(_data!) as Map<String, dynamic>);
}
