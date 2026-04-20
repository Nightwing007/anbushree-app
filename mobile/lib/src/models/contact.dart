class Contact {
  const Contact({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    required this.isPrimary,
  });

  final int id;
  final String name;
  final String email;
  final String? phone;
  final bool isPrimary;

  factory Contact.fromJson(Map<String, dynamic> json) {
    return Contact(
      id: (json['id'] as num).toInt(),
      name: (json['name'] ?? '') as String,
      email: (json['email'] ?? '') as String,
      phone: json['phone'] as String?,
      isPrimary: (json['is_primary'] ?? false) as bool,
    );
  }
}
