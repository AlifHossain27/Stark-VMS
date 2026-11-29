class AlertCounts {
  final int expiringSoon;
  final int expired;

  const AlertCounts({
    required this.expiringSoon,
    required this.expired,
  });

  static const empty = AlertCounts(expiringSoon: 0, expired: 0);

  bool get isEmpty => expiringSoon == 0 && expired == 0;

  factory AlertCounts.fromJson(Map<String, dynamic> json) {
    return AlertCounts(
      expiringSoon: (json['expiringSoon'] as num?)?.toInt() ?? 0,
      expired: (json['expired'] as num?)?.toInt() ?? 0,
    );
  }
}
