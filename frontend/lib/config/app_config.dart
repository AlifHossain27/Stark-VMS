/// Application-wide configuration constants.
class AppConfig {
  AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const String currencyCode = 'BDT';
  static const String currency = currencyCode;

  static const Duration requestTimeout = Duration(seconds: 60);
  static const Duration slowRequestThreshold = Duration(seconds: 5);
  static const Duration searchDebounce = Duration(milliseconds: 300);

  static const int maxProfilePictureBytes = 2 * 1024 * 1024; // 2 MB
  static const int maxLicenseDocumentBytes = 5 * 1024 * 1024; // 5 MB
  static const int maxVehicleDocumentBytes = 5 * 1024 * 1024; // 5 MB

  static const List<String> profilePictureMimeTypes = [
    'image/jpeg',
    'image/png',
  ];

  static const List<String> licenseDocumentMimeTypes = [
    'application/pdf',
    'image/jpeg',
    'image/png',
  ];

  static const List<String> vehicleDocumentMimeTypes = [
    'application/pdf',
    'image/jpeg',
    'image/png',
  ];
}
