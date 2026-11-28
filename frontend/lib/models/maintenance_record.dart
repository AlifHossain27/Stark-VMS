class MaintenanceRecord {
  static const List<String> maintenanceTypes = [
    'ROUTINE_SERVICE',
    'REPAIR',
    'INSPECTION',
    'OIL_CHANGE',
    'TIRE_REPLACEMENT',
    'BATTERY',
    'OTHER',
  ];

  final int id;
  final int vehicleId;
  final String vehicleNumber;
  final String serviceDate;
  final String maintenanceType;
  final double cost;
  final String workshop;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const MaintenanceRecord({
    required this.id,
    required this.vehicleId,
    required this.vehicleNumber,
    required this.serviceDate,
    required this.maintenanceType,
    required this.cost,
    required this.workshop,
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  factory MaintenanceRecord.fromJson(Map<String, dynamic> json) {
    return MaintenanceRecord(
      id: (json['id'] as num).toInt(),
      vehicleId: (json['vehicleId'] as num).toInt(),
      vehicleNumber: json['vehicleNumber'] as String? ?? '',
      serviceDate: json['serviceDate'] as String? ?? '',
      maintenanceType: json['maintenanceType'] as String? ?? 'OTHER',
      cost: (json['cost'] as num?)?.toDouble() ?? 0.0,
      workshop: json['workshop'] as String? ?? '',
      notes: json['notes'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }
}

class MaintenanceSummary {
  final int recordCount;
  final double totalCost;
  final String? lastServiceDate;

  const MaintenanceSummary({
    required this.recordCount,
    required this.totalCost,
    this.lastServiceDate,
  });

  factory MaintenanceSummary.fromJson(Map<String, dynamic> json) {
    return MaintenanceSummary(
      recordCount: (json['recordCount'] as num?)?.toInt() ?? 0,
      totalCost: (json['totalCost'] as num?)?.toDouble() ?? 0.0,
      lastServiceDate: json['lastServiceDate'] as String?,
    );
  }
}
