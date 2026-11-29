class AlertItem {
  final String id;
  final String type;
  final int sourceId;
  final String title;
  final String? subtitle;
  final String? documentType;
  final int? driverId;
  final String? driverName;
  final String? licenseNumber;
  final String? verificationStatus;
  final String expiryDate;
  final String expiryStatus;
  final int? vehicleId;
  final String? vehicleNumber;
  final String? fileUrl;
  final String? fileName;
  final int? fileSize;
  final String? contentType;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AlertItem({
    required this.id,
    required this.type,
    required this.sourceId,
    required this.title,
    this.subtitle,
    this.documentType,
    this.driverId,
    this.driverName,
    this.licenseNumber,
    this.verificationStatus,
    required this.expiryDate,
    required this.expiryStatus,
    this.vehicleId,
    this.vehicleNumber,
    this.fileUrl,
    this.fileName,
    this.fileSize,
    this.contentType,
    this.createdAt,
    this.updatedAt,
  });

  bool get isLicense => type == 'DRIVER_LICENSE';

  String get typeLabel => isLicense ? 'Driver license' : 'Vehicle document';

  String get kindLabel => isLicense ? 'DRIVER LICENSE' : 'DOCUMENT';

  String? get targetRoute {
    if (isLicense) {
      return driverId != null ? '/drivers/$driverId' : null;
    }
    return vehicleId != null ? '/vehicles/$vehicleId' : null;
  }

  String get targetLabel {
    if (isLicense) {
      return driverName ?? 'Driver #$sourceId';
    }
    return vehicleNumber?.isNotEmpty == true
        ? vehicleNumber!
        : (vehicleId != null ? 'Vehicle #$vehicleId' : 'Vehicle');
  }

  String get detailLabel {
    if (isLicense) {
      return licenseNumber?.isNotEmpty == true ? licenseNumber! : 'License';
    }
    return documentType?.isNotEmpty == true
        ? _formatEnum(documentType!)
        : (subtitle?.isNotEmpty == true ? subtitle! : 'Document');
  }

  bool get hasFile => fileUrl != null && fileUrl!.isNotEmpty;

  String get fileSizeFormatted {
    final size = fileSize;
    if (size == null) return '—';
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) {
      return '${(size / 1024).toStringAsFixed(1)} KB';
    }
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  factory AlertItem.fromJson(Map<String, dynamic> json) {
    return AlertItem(
      id: json['id'] as String? ?? '',
      type: json['type'] as String? ?? 'DOCUMENT',
      sourceId: (json['sourceId'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String?,
      documentType: json['documentType'] as String?,
      driverId: (json['driverId'] as num?)?.toInt(),
      driverName: json['driverName'] as String?,
      licenseNumber: json['licenseNumber'] as String?,
      verificationStatus: json['verificationStatus'] as String?,
      expiryDate: json['expiryDate'] as String? ?? '',
      expiryStatus: json['expiryStatus'] as String? ?? '',
      vehicleId: (json['vehicleId'] as num?)?.toInt(),
      vehicleNumber: json['vehicleNumber'] as String?,
      fileUrl: json['fileUrl'] as String?,
      fileName: json['fileName'] as String?,
      fileSize: (json['fileSize'] as num?)?.toInt(),
      contentType: json['contentType'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }

  static String _formatEnum(String value) {
    return value
        .toLowerCase()
        .split('_')
        .map((part) => part.isEmpty ? part : part[0].toUpperCase() + part.substring(1))
        .join(' ');
  }
}
