class Guardian {
  const Guardian({
    required this.guardianId,
    required this.id,
    required this.name,
    required this.email,
    this.phone,
  });

  final int guardianId;
  final int id;
  final String name;
  final String email;
  final String? phone;

  factory Guardian.fromJson(Map<String, dynamic> json) {
    return Guardian(
      guardianId: (json['guardian_id'] as num).toInt(),
      id: (json['id'] as num).toInt(),
      name: (json['name'] ?? '') as String,
      email: (json['email'] ?? '') as String,
      phone: json['phone'] as String?,
    );
  }
}
