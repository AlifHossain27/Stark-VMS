import 'package:frontend/providers/alerts_provider.dart';
import 'package:frontend/services/alert_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Alerts provider for shell/layout tests. It never hits the network.
AlertsProvider fakeAlertsProvider({
  int expiringSoon = 0,
  int expired = 0,
}) {
  return AlertsProvider(
    apiService: AlertApiService(
      client: MockClient((request) async {
        if (request.url.path == '/api/alerts/counts') {
          return http.Response(
            '{"expiringSoon":$expiringSoon,"expired":$expired}',
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          '{}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    ),
  );
}
