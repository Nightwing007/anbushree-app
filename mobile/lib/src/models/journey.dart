class Journey {
  const Journey({
    required this.id,
    required this.startLat,
    required this.startLng,
    required this.destinationLat,
    required this.destinationLng,
    required this.durationMinutes,
    required this.status,
    required this.sosTriggered,
    required this.startTime,
    required this.expectedEndTime,
    this.endTime,
  });

  final int id;
  final double startLat;
  final double startLng;
  final double destinationLat;
  final double destinationLng;
  final int durationMinutes;
  final String status;
  final bool sosTriggered;
  final DateTime startTime;
  final DateTime expectedEndTime;
  final DateTime? endTime;

  static DateTime _parseServerDateTime(String raw) {
    final value = raw.trim();
    final hasZone = RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(value);

    if (hasZone) {
      return DateTime.parse(value).toLocal();
    }

    // SQLite can return UTC timestamps without timezone suffix.
    // Treat such values as UTC to avoid immediate timer expiry on local devices.
    return DateTime.parse('${value}Z').toLocal();
  }

  factory Journey.fromJson(Map<String, dynamic> json) {
    return Journey(
      id: (json['id'] as num).toInt(),
      startLat: (json['start_lat'] as num).toDouble(),
      startLng: (json['start_lng'] as num).toDouble(),
      destinationLat: (json['destination_lat'] as num).toDouble(),
      destinationLng: (json['destination_lng'] as num).toDouble(),
      durationMinutes: (json['duration_minutes'] as num).toInt(),
      status: (json['status'] ?? '') as String,
      sosTriggered: (json['sos_triggered'] ?? false) as bool,
      startTime: _parseServerDateTime(json['start_time'] as String),
      expectedEndTime: _parseServerDateTime(json['expected_end_time'] as String),
      endTime: json['end_time'] == null
          ? null
          : _parseServerDateTime(json['end_time'] as String),
    );
  }
}
