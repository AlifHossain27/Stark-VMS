class DriverSummary {
  final int id;
  final String fullName;
  final String? phone;
  final String? email;
  final String? profilePictureUrl;
  final DateTime? licenseExpiryDate;
  final String? licenseExpiryStatus;
  final String? verificationStatus;
  final String? licenseNumber;
  final DateTime? dateOfBirth;
  final String? address;

  const DriverSummary({
    required this.id,
    required this.fullName,
    this.phone,
    this.email,
    this.profilePictureUrl,
    this.licenseExpiryDate,
    this.licenseExpiryStatus,
    this.verificationStatus,
    this.licenseNumber,
    this.dateOfBirth,
    this.address,
  });

  factory DriverSummary.fromJson(Map<String, dynamic> json) {
    return DriverSummary(
      id: (json['id'] as num).toInt(),
      fullName: json['fullName'] as String? ?? '',
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      profilePictureUrl: json['profilePictureUrl'] as String?,
      licenseExpiryDate: json['licenseExpiryDate'] != null
          ? DateTime.tryParse(json['licenseExpiryDate'] as String)
          : null,
      licenseExpiryStatus: json['licenseExpiryStatus'] as String?,
      verificationStatus: json['verificationStatus'] as String?,
      licenseNumber: json['licenseNumber'] as String?,
      dateOfBirth: json['dateOfBirth'] != null
          ? DateTime.tryParse(json['dateOfBirth'] as String)
          : null,
      address: json['address'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fullName': fullName,
      'phone': phone,
      'email': email,
      'profilePictureUrl': profilePictureUrl,
      if (licenseExpiryDate != null)
        'licenseExpiryDate': licenseExpiryDate!.toIso8601String(),
      'licenseExpiryStatus': licenseExpiryStatus,
      'verificationStatus': verificationStatus,
      'licenseNumber': licenseNumber,
      if (dateOfBirth != null) 'dateOfBirth': dateOfBirth!.toIso8601String(),
      'address': address,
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
