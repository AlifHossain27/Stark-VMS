class VehicleDocument {
  static const List<String> documentTypes = [
    'REGISTRATION',
    'TAX_TOKEN',
    'INSURANCE',
    'FITNESS_CERTIFICATE',
    'OTHER',
  ];

  static const List<String> namedDocumentTypes = [
    'REGISTRATION',
    'TAX_TOKEN',
    'INSURANCE',
    'FITNESS_CERTIFICATE',
  ];

  final int id;
  final int vehicleId;
  final String vehicleNumber;
  final String documentType;
  final String? documentNumber;
  final String? issueDate;
  final String? expiryDate;
  final String expiryStatus;
  final String? notes;
  final String fileName;
  final int fileSize;
  final String contentType;
  final String fileUrl;
  final String uploadedByName;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get name => (documentNumber != null && documentNumber!.isNotEmpty)
      ? documentNumber!
      : (fileName.isNotEmpty ? fileName : documentType);

  String get fileSizeFormatted {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  const VehicleDocument({
    required this.id,
    required this.vehicleId,
    required this.vehicleNumber,
    required this.documentType,
    this.documentNumber,
    this.issueDate,
    this.expiryDate,
    required this.expiryStatus,
    this.notes,
    required this.fileName,
    required this.fileSize,
    required this.contentType,
    required this.fileUrl,
    required this.uploadedByName,
    this.createdAt,
    this.updatedAt,
  });

  factory VehicleDocument.fromJson(Map<String, dynamic> json) {
    return VehicleDocument(
      id: (json['id'] as num).toInt(),
      vehicleId: (json['vehicleId'] as num).toInt(),
      vehicleNumber: json['vehicleNumber'] as String? ?? '',
      documentType: json['documentType'] as String? ?? 'OTHER',
      documentNumber: json['documentNumber'] as String?,
      issueDate: json['issueDate'] as String?,
      expiryDate: json['expiryDate'] as String?,
      expiryStatus: json['expiryStatus'] as String? ?? 'NO_EXPIRY',
      notes: json['notes'] as String?,
      fileName: json['fileName'] as String? ?? '',
      fileSize: (json['fileSize'] as num?)?.toInt() ?? 0,
      contentType: json['contentType'] as String? ?? '',
      fileUrl: json['fileUrl'] as String? ?? '',
      uploadedByName: json['uploadedByName'] as String? ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }
}
