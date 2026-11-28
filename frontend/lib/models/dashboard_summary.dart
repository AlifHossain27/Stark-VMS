import 'maintenance_record.dart';
import 'vehicle_document.dart';

class DashboardSummary {
  final VehiclesSummary vehicles;
  final DriversSummary drivers;
  final DocumentsSummary documents;
  final MaintenanceStats maintenance;
  final List<MaintenanceRecord> recentMaintenance;
  final List<VehicleDocument> expiringDocuments;

  const DashboardSummary({
    required this.vehicles,
    required this.drivers,
    required this.documents,
    required this.maintenance,
    required this.recentMaintenance,
    required this.expiringDocuments,
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    final recentList = json['recentMaintenance'] as List<dynamic>? ?? const [];
    final expiringList = json['expiringDocuments'] as List<dynamic>? ?? const [];

    return DashboardSummary(
      vehicles: VehiclesSummary.fromJson(
        json['vehicles'] as Map<String, dynamic>? ?? const {},
      ),
      drivers: DriversSummary.fromJson(
        json['drivers'] as Map<String, dynamic>? ?? const {},
      ),
      documents: DocumentsSummary.fromJson(
        json['documents'] as Map<String, dynamic>? ?? const {},
      ),
      maintenance: MaintenanceStats.fromJson(
        json['maintenance'] as Map<String, dynamic>? ?? const {},
      ),
      recentMaintenance: recentList
          .map((e) => MaintenanceRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
      expiringDocuments: expiringList
          .map((e) => VehicleDocument.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class VehiclesSummary {
  final int total;
  final int active;
  final int inactive;
  final int maintenance;

  const VehiclesSummary({
    required this.total,
    required this.active,
    required this.inactive,
    required this.maintenance,
  });

  factory VehiclesSummary.fromJson(Map<String, dynamic> json) {
    return VehiclesSummary(
      total: (json['total'] as num?)?.toInt() ?? 0,
      active: (json['active'] as num?)?.toInt() ?? 0,
      inactive: (json['inactive'] as num?)?.toInt() ?? 0,
      maintenance: (json['maintenance'] as num?)?.toInt() ?? 0,
    );
  }
}

class DriversSummary {
  final int total;
  final int verified;
  final int pending;
  final int rejected;
  final int incomplete;
  final int assigned;
  final int available;

  const DriversSummary({
    required this.total,
    required this.verified,
    required this.pending,
    required this.rejected,
    required this.incomplete,
    required this.assigned,
    required this.available,
  });

  factory DriversSummary.fromJson(Map<String, dynamic> json) {
    return DriversSummary(
      total: (json['total'] as num?)?.toInt() ?? 0,
      verified: (json['verified'] as num?)?.toInt() ?? 0,
      pending: (json['pending'] as num?)?.toInt() ?? 0,
      rejected: (json['rejected'] as num?)?.toInt() ?? 0,
      incomplete: (json['incomplete'] as num?)?.toInt() ?? 0,
      assigned: (json['assigned'] as num?)?.toInt() ?? 0,
      available: (json['available'] as num?)?.toInt() ?? 0,
    );
  }
}

class DocumentsSummary {
  final int total;
  final int valid;
  final int expiringSoon;
  final int expired;
  final int noExpiry;
  final int expiringSoonDays;

  const DocumentsSummary({
    required this.total,
    required this.valid,
    required this.expiringSoon,
    required this.expired,
    required this.noExpiry,
    required this.expiringSoonDays,
  });

  factory DocumentsSummary.fromJson(Map<String, dynamic> json) {
    return DocumentsSummary(
      total: (json['total'] as num?)?.toInt() ?? 0,
      valid: (json['valid'] as num?)?.toInt() ?? 0,
      expiringSoon: (json['expiringSoon'] as num?)?.toInt() ?? 0,
      expired: (json['expired'] as num?)?.toInt() ?? 0,
      noExpiry: (json['noExpiry'] as num?)?.toInt() ?? 0,
      expiringSoonDays: (json['expiringSoonDays'] as num?)?.toInt() ?? 30,
    );
  }
}

class MaintenanceStats {
  final int totalRecords;
  final int recordsThisMonth;
  final double costThisMonth;
  final double totalCost;
  final List<MonthlyMaintenance> monthly;

  const MaintenanceStats({
    required this.totalRecords,
    required this.recordsThisMonth,
    required this.costThisMonth,
    required this.totalCost,
    required this.monthly,
  });

  factory MaintenanceStats.fromJson(Map<String, dynamic> json) {
    final monthlyList = json['monthly'] as List<dynamic>? ?? const [];
    return MaintenanceStats(
      totalRecords: (json['totalRecords'] as num?)?.toInt() ?? 0,
      recordsThisMonth: (json['recordsThisMonth'] as num?)?.toInt() ?? 0,
      costThisMonth: (json['costThisMonth'] as num?)?.toDouble() ?? 0.0,
      totalCost: (json['totalCost'] as num?)?.toDouble() ?? 0.0,
      monthly: monthlyList
          .map((e) => MonthlyMaintenance.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class MonthlyMaintenance {
  final String month;
  final int count;
  final double totalCost;

  const MonthlyMaintenance({
    required this.month,
    required this.count,
    required this.totalCost,
  });

  factory MonthlyMaintenance.fromJson(Map<String, dynamic> json) {
    return MonthlyMaintenance(
      month: json['month'] as String? ?? '',
      count: (json['count'] as num?)?.toInt() ?? 0,
      totalCost: (json['totalCost'] as num?)?.toDouble() ?? 0.0,
    );
  }

  int get recordCount => count;
}

typedef VehicleSummary = VehiclesSummary;
typedef DriverSummaryStats = DriversSummary;
typedef DocumentSummary = DocumentsSummary;
typedef MaintenanceSummaryStats = MaintenanceStats;
