import 'engine_id.dart';

enum ExecutionStatus { idle, running, completed, failed, cancelled }

class ExecutionRecord {
  const ExecutionRecord({
    required this.id,
    required this.moduleId,
    required this.title,
    required this.target,
    required this.engine,
    required this.startedAt,
    required this.durationMs,
    required this.exitCode,
    required this.output,
    required this.status,
  });

  final String id;
  final String moduleId;
  final String title;
  final String target;
  final EngineId engine;
  final DateTime startedAt;
  final int durationMs;
  final int? exitCode;
  final String output;
  final ExecutionStatus status;

  bool get succeeded => status == ExecutionStatus.completed && exitCode == 0;

  Map<String, Object?> toJson() => {
        'id': id,
        'moduleId': moduleId,
        'title': title,
        'target': target,
        'engine': engine.name,
        'startedAt': startedAt.toIso8601String(),
        'durationMs': durationMs,
        'exitCode': exitCode,
        'output': output,
        'status': status.name,
      };

  factory ExecutionRecord.fromJson(Map<String, Object?> json) {
    return ExecutionRecord(
      id: json['id'] as String? ?? '',
      moduleId: json['moduleId'] as String? ?? '',
      title: json['title'] as String? ?? 'Operation',
      target: json['target'] as String? ?? '',
      engine: EngineId.fromWire(json['engine'] as String? ?? 'sandbox'),
      startedAt: DateTime.tryParse(json['startedAt'] as String? ?? '') ?? DateTime.now(),
      durationMs: json['durationMs'] as int? ?? 0,
      exitCode: json['exitCode'] as int?,
      output: json['output'] as String? ?? '',
      status: ExecutionStatus.values.firstWhere(
        (status) => status.name == json['status'],
        orElse: () => ExecutionStatus.failed,
      ),
    );
  }
}

class OperationRequest {
  const OperationRequest({
    required this.id,
    required this.moduleId,
    required this.title,
    this.target = '',
    this.engine = EngineId.sandbox,
    this.command,
    this.arguments = const [],
    this.timeoutSeconds = 60,
  });

  final String id;
  final String moduleId;
  final String title;
  final String target;
  final EngineId engine;
  final String? command;
  final List<String> arguments;
  final int timeoutSeconds;
}

class ExecutionState {
  const ExecutionState({
    this.status = ExecutionStatus.idle,
    this.output = '',
    this.record,
    this.error,
  });

  final ExecutionStatus status;
  final String output;
  final ExecutionRecord? record;
  final String? error;

  bool get isRunning => status == ExecutionStatus.running;

  ExecutionState copyWith({
    ExecutionStatus? status,
    String? output,
    ExecutionRecord? record,
    String? error,
    bool clearError = false,
  }) {
    return ExecutionState(
      status: status ?? this.status,
      output: output ?? this.output,
      record: record ?? this.record,
      error: clearError ? null : (error ?? this.error),
    );
  }
}
