class User {
  final int id;
  final String fullName;
  final String email;
  final String role;
  final String? driverVerificationStatus;
  final DateTime? createdAt;

  const User({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.driverVerificationStatus,
    this.createdAt,
  });

  String get normalizedRole => role.toUpperCase();
  bool get isAdmin => normalizedRole == 'ADMIN';
  bool get isUser => normalizedRole == 'USER';
  bool get isDriver => normalizedRole == 'DRIVER';

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: (json['id'] as num).toInt(),
      fullName: json['fullName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? 'USER',
      driverVerificationStatus: json['driverVerificationStatus'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fullName': fullName,
      'email': email,
      'role': role,
      'driverVerificationStatus': driverVerificationStatus,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    };
  }

  User copyWith({
    int? id,
    String? fullName,
    String? email,
    String? role,
    String? driverVerificationStatus,
    bool clearDriverVerificationStatus = false,
    DateTime? createdAt,
  }) {
    return User(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      role: role ?? this.role,
      driverVerificationStatus: clearDriverVerificationStatus
          ? null
          : (driverVerificationStatus ?? this.driverVerificationStatus),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is User &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          email == other.email &&
          role == other.role &&
          driverVerificationStatus == other.driverVerificationStatus;

  @override
  int get hashCode =>
      id.hashCode ^
      email.hashCode ^
      role.hashCode ^
      (driverVerificationStatus?.hashCode ?? 0);
}
