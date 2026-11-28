class DriverSummary {
  final int id;
  final String fullName;
  final String? phone;
  final String? profilePictureUrl;

  const DriverSummary({
    required this.id,
    required this.fullName,
    this.phone,
    this.profilePictureUrl,
  });

  factory DriverSummary.fromJson(Map<String, dynamic> json) {
    return DriverSummary(
      id: (json['id'] as num).toInt(),
      fullName: json['fullName'] as String? ?? '',
      phone: json['phone'] as String?,
      profilePictureUrl: json['profilePictureUrl'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fullName': fullName,
      'phone': phone,
      'profilePictureUrl': profilePictureUrl,
    };
  }
}

class AssignedVehicle {
  final int id;
  final String vehicleNumber;
  final String brand;
  final String model;

  const AssignedVehicle({
    required this.id,
    required this.vehicleNumber,
    required this.brand,
    required this.model,
  });

  factory AssignedVehicle.fromJson(Map<String, dynamic> json) {
    return AssignedVehicle(
      id: (json['id'] as num).toInt(),
      vehicleNumber: json['vehicleNumber'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      model: json['model'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'vehicleNumber': vehicleNumber,
      'brand': brand,
      'model': model,
    };
  }
}
