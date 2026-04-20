class AlertHistoryItem {
  const AlertHistoryItem({
    required this.id,
    required this.message,
    required this.latitude,
    required this.longitude,
    required this.source,
    required this.status,
    required this.recipientCount,
    required this.recipientEmails,
    required this.createdAt,
  });

  final int id;
  final String message;
  final double latitude;
  final double longitude;
  final String source;
  final String status;
  final int recipientCount;
  final List<String> recipientEmails;
  final DateTime createdAt;

  factory AlertHistoryItem.fromJson(Map<String, dynamic> json) {
    final rawRecipients =
        (json['recipient_emails'] as List<dynamic>? ?? <dynamic>[])
            .whereType<String>()
            .toList();

    return AlertHistoryItem(
      id: (json['id'] as num).toInt(),
      message: (json['message'] ?? '') as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      source: (json['source'] ?? 'manual') as String,
      status: (json['status'] ?? 'failed') as String,
      recipientCount: (json['recipient_count'] as num).toInt(),
      recipientEmails: rawRecipients,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
