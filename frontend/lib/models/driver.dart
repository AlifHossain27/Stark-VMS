import 'driver_summary.dart';

class Driver {
  static const List<String> verificationStatuses = [
    'INCOMPLETE',
    'PENDING',
    'VERIFIED',
    'REJECTED',
  ];

  final int id;
  final int? userId;
  final String fullName;
  final String? phone;
  final String? email;
  final String? dateOfBirth;
  final String? address;
  final String? licenseNumber;
  final String? licenseExpiryDate;
  final String? licenseExpiryStatus;
  final String? licenseDocumentUrl;
  final String? licenseDocumentFileName;
  final String? licenseDocumentContentType;
  final String? profilePictureUrl;
  final String verificationStatus;
  final String? rejectionReason;
  final DateTime? submittedAt;
  final DateTime? verifiedAt;
  final String? verifiedByName;
  final AssignedVehicle? assignedVehicle;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Driver({
    required this.id,
    this.userId,
    required this.fullName,
    this.phone,
    this.email,
    this.dateOfBirth,
    this.address,
    this.licenseNumber,
    this.licenseExpiryDate,
    this.licenseExpiryStatus,
    this.licenseDocumentUrl,
    this.licenseDocumentFileName,
    this.licenseDocumentContentType,
    this.profilePictureUrl,
    required this.verificationStatus,
    this.rejectionReason,
    this.submittedAt,
    this.verifiedAt,
    this.verifiedByName,
    this.assignedVehicle,
    this.createdAt,
    this.updatedAt,
  });

  bool get isIncomplete => verificationStatus == 'INCOMPLETE';
  bool get isPending => verificationStatus == 'PENDING';
  bool get isVerified => verificationStatus == 'VERIFIED';
  bool get isRejected => verificationStatus == 'REJECTED';

  factory Driver.fromJson(Map<String, dynamic> json) {
    return Driver(
      id: (json['id'] as num).toInt(),
      userId: (json['userId'] as num?)?.toInt(),
      fullName: json['fullName'] as String? ?? '',
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      dateOfBirth: json['dateOfBirth'] as String?,
      address: json['address'] as String?,
      licenseNumber: json['licenseNumber'] as String?,
      licenseExpiryDate: json['licenseExpiryDate'] as String?,
      licenseExpiryStatus: json['licenseExpiryStatus'] as String?,
      licenseDocumentUrl: json['licenseDocumentUrl'] as String?,
      licenseDocumentFileName: json['licenseDocumentFileName'] as String?,
      licenseDocumentContentType: json['licenseDocumentContentType'] as String?,
      profilePictureUrl: json['profilePictureUrl'] as String?,
      verificationStatus: json['verificationStatus'] as String? ?? 'INCOMPLETE',
      rejectionReason: json['rejectionReason'] as String?,
      submittedAt: json['submittedAt'] != null
          ? DateTime.tryParse(json['submittedAt'] as String)
          : null,
      verifiedAt: json['verifiedAt'] != null
          ? DateTime.tryParse(json['verifiedAt'] as String)
          : null,
      verifiedByName: json['verifiedByName'] as String?,
      assignedVehicle: json['assignedVehicle'] != null
          ? AssignedVehicle.fromJson(
              json['assignedVehicle'] as Map<String, dynamic>,
            )
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }
}

class DriverOption {
  final int id;
  final String fullName;
  final String? phone;
  final String? profilePictureUrl;
  final String licenseExpiryStatus;
  final int? assignedVehicleId;
  final String? assignedVehicleNumber;

  const DriverOption({
    required this.id,
    required this.fullName,
    this.phone,
    this.profilePictureUrl,
    required this.licenseExpiryStatus,
    this.assignedVehicleId,
    this.assignedVehicleNumber,
  });

  bool get isLicenseExpired => licenseExpiryStatus == 'EXPIRED';

  factory DriverOption.fromJson(Map<String, dynamic> json) {
    return DriverOption(
      id: (json['id'] as num).toInt(),
      fullName: json['fullName'] as String? ?? '',
      phone: json['phone'] as String?,
      profilePictureUrl: json['profilePictureUrl'] as String?,
      licenseExpiryStatus: json['licenseExpiryStatus'] as String? ?? 'VALID',
      assignedVehicleId: (json['assignedVehicleId'] as num?)?.toInt(),
      assignedVehicleNumber: json['assignedVehicleNumber'] as String?,
    );
  }
}
