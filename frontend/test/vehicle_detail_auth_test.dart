import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/user.dart';
import 'package:frontend/providers/auth_provider.dart';
import 'package:frontend/screens/driver_vehicle_screen.dart';
import 'package:frontend/screens/vehicle_detail_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

AuthProvider _auth({required String role}) {
  final auth = AuthProvider();
  auth.setSessionForTest(
    token: 'test-token',
    user: User(
      id: 1,
      fullName: role == 'ADMIN' ? 'Tony Stark' : 'Happy Hogan',
      email: '${role.toLowerCase()}@stark.com',
      role: role,
    ),
  );
  return auth;
}

Map<String, String> _jsonHeaders() => const {
      'Content-Type': 'application/json',
    };

http.Response _jsonResponse(Object body, {int statusCode = 200}) =>
    http.Response(
      jsonEncode(body),
      statusCode,
      headers: _jsonHeaders(),
    );

void main() {
  testWidgets('vehicle detail sends the bearer token and renders the vehicle',
      (tester) async {
    final requestedPaths = <String>[];

    final client = MockClient((request) async {
      requestedPaths.add(request.url.path);
      expect(
        request.headers['Authorization'],
        'Bearer test-token',
        reason: '${request.method} ${request.url.path} must be authenticated',
      );

      switch (request.url.path) {
        case '/api/vehicles/3':
          return _jsonResponse({
            'id': 3,
            'vehicleNumber': 'DHAKA-GA-11-2233',
            'brand': 'Toyota',
            'model': 'Hiace',
            'company': 'Stark Logistics',
            'vehicleType': 'VAN',
            'status': 'ACTIVE',
            'driver': {
              'id': 7,
              'fullName': 'Happy Hogan',
              'phone': '+8801700000000',
              'verificationStatus': 'VERIFIED',
            },
            'expiredDocumentCount': 0,
            'expiringSoonDocumentCount': 0,
            'createdAt': '2026-11-01T08:00:00Z',
            'updatedAt': '2026-11-02T08:00:00Z',
          });
        case '/api/vehicles/3/documents':
          return _jsonResponse(<dynamic>[]);
        case '/api/vehicles/3/maintenance':
          return _jsonResponse({
            'content': <dynamic>[],
            'page': 0,
            'size': 10,
            'totalElements': 0,
            'totalPages': 0,
            'first': true,
            'last': true,
          });
        case '/api/vehicles/3/maintenance/summary':
          return _jsonResponse({
            'recordCount': 0,
            'totalCost': 0,
          });
        default:
          return http.Response('Not found', 404);
      }
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: _auth(role: 'ADMIN'),
        child: MaterialApp(
          home: Scaffold(
            body: VehicleDetailScreen(vehicleId: 3, httpClient: client),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(requestedPaths, contains('/api/vehicles/3'));
    expect(find.text('DHAKA-GA-11-2233'), findsWidgets);
    expect(find.byKey(const Key('vehicle-detail-header')), findsOneWidget);
    expect(find.text('Failed to load vehicle'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('driver assigned vehicle screen sends the bearer token',
      (tester) async {
    final requestedPaths = <String>[];

    final client = MockClient((request) async {
      requestedPaths.add(request.url.path);
      expect(
        request.headers['Authorization'],
        'Bearer test-token',
        reason: '${request.method} ${request.url.path} must be authenticated',
      );

      if (request.url.path == '/api/drivers/me') {
        return _jsonResponse({
          'id': 7,
          'userId': 11,
          'fullName': 'Happy Hogan',
          'email': 'driver@stark.com',
          'verificationStatus': 'VERIFIED',
          'assignedVehicle': null,
        });
      }
      return http.Response('Not found', 404);
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: _auth(role: 'DRIVER'),
        child: MaterialApp(
          home: Scaffold(body: DriverVehicleScreen(httpClient: client)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(requestedPaths, contains('/api/drivers/me'));
    expect(find.text('No Vehicle Assigned'), findsOneWidget);
    expect(find.text('Failed to load vehicle'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('driver vehicle screen allows maintenance writes',
      (tester) async {
    final client = MockClient((request) async {
      switch (request.url.path) {
        case '/api/drivers/me':
          return _jsonResponse({
            'id': 7,
            'userId': 11,
            'fullName': 'Happy Hogan',
            'email': 'driver@stark.com',
            'verificationStatus': 'VERIFIED',
            'assignedVehicle': {
              'id': 3,
              'vehicleNumber': 'DHAKA-GA-11-2233',
              'brand': 'Toyota',
              'model': 'Hiace',
            },
          });
        case '/api/vehicles/3':
          return _jsonResponse({
            'id': 3,
            'vehicleNumber': 'DHAKA-GA-11-2233',
            'brand': 'Toyota',
            'model': 'Hiace',
            'company': 'Stark Logistics',
            'vehicleType': 'VAN',
            'status': 'ACTIVE',
            'expiredDocumentCount': 0,
            'expiringSoonDocumentCount': 0,
          });
        case '/api/vehicles/3/documents':
          return _jsonResponse(<dynamic>[]);
        case '/api/vehicles/3/maintenance':
          return _jsonResponse({
            'content': [
              {
                'id': 21,
                'vehicleId': 3,
                'vehicleNumber': 'DHAKA-GA-11-2233',
                'serviceDate': '2026-10-01',
                'maintenanceType': 'OIL_CHANGE',
                'cost': 15000.00,
                'workshop': 'Stark Motors',
              },
            ],
            'page': 0,
            'size': 10,
            'totalElements': 1,
            'totalPages': 1,
            'first': true,
            'last': true,
          });
        case '/api/vehicles/3/maintenance/summary':
          return _jsonResponse({
            'recordCount': 1,
            'totalCost': 15000.00,
            'lastServiceDate': '2026-10-01',
          });
        default:
          return http.Response('Not found', 404);
      }
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: _auth(role: 'DRIVER'),
        child: MaterialApp(
          home: Scaffold(body: DriverVehicleScreen(httpClient: client)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Maintenance'));
    await tester.tap(find.text('Maintenance'));
    await tester.pumpAndSettle();

    expect(find.text('Log Service'), findsOneWidget);
    expect(find.byTooltip('Edit record'), findsOneWidget);
    expect(find.byTooltip('Delete record'), findsNothing);

    await tester.ensureVisible(find.text('Log Service'));
    await tester.tap(find.text('Log Service'));
    await tester.pumpAndSettle();

    expect(find.text('Log Service Record'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
