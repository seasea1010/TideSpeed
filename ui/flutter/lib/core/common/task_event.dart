enum TaskEventType {
  done(1, 'task.done'),
  error(2, 'task.error'),
  virusTotal(64, 'task.virustotal');

  const TaskEventType(this.mask, this.wireName);

  final int mask;
  final String wireName;

  static TaskEventType fromWireName(String value) {
    return values.firstWhere(
      (type) => type.wireName == value,
      orElse: () => throw FormatException('Unknown task event type: $value'),
    );
  }
}

extension TaskEventTypeSet on Set<TaskEventType> {
  int get mask => fold(0, (value, type) => value | type.mask);
}

class TaskEvent {
  const TaskEvent({
    required this.type,
    required this.taskId,
    required this.name,
    this.error,
    this.virusTotalDetected = 0,
    this.virusTotalTotal = 0,
  });

  final TaskEventType type;
  final String taskId;
  final String name;
  final String? error;
  final int virusTotalDetected;
  final int virusTotalTotal;

  factory TaskEvent.fromJson(Map<String, dynamic> json) {
    return TaskEvent(
      type: TaskEventType.fromWireName(json['type'] as String),
      taskId: json['taskId'] as String,
      name: json['name'] as String? ?? '',
      error: json['error'] as String?,
      virusTotalDetected: json['virusTotalDetected'] as int? ?? 0,
      virusTotalTotal: json['virusTotalTotal'] as int? ?? 0,
    );
  }
}
