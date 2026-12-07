import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/formatters.dart';
import '../models/execution.dart';

const _historyKey = 'stryker.history.v1';
const _maxRecords = 100;
const _maxStoredOutput = 32000;

class HistoryRepository {
  const HistoryRepository(this._preferences);

  final SharedPreferences _preferences;

  List<ExecutionRecord> load() {
    final raw = _preferences.getString(_historyKey);
    if (raw == null) return const [];
    try {
      final json = jsonDecode(raw) as List<dynamic>;
      return json
          .whereType<Map<String, dynamic>>()
          .map(ExecutionRecord.fromJson)
          .where((record) => record.id.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> append(ExecutionRecord record) async {
    final stored = ExecutionRecord(
      id: record.id,
      moduleId: record.moduleId,
      title: record.title,
      target: record.target,
      engine: record.engine,
      startedAt: record.startedAt,
      durationMs: record.durationMs,
      exitCode: record.exitCode,
      output: truncateOutput(record.output, maxLength: _maxStoredOutput),
      status: record.status,
    );
    final records = [stored, ...load()].take(_maxRecords).toList();
    await _preferences.setString(_historyKey, jsonEncode(records.map((record) => record.toJson()).toList()));
  }

  Future<void> clear() => _preferences.remove(_historyKey);
}
