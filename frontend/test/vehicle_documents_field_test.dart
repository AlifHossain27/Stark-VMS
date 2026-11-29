import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/widgets/vehicle_documents_field.dart';

Widget _createWidget() {
  return const MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: VehicleDocumentsField())),
  );
}

void main() {
  group('VehicleDocumentsField', () {
    testWidgets('validates the required file and named-type expiry', (
      tester,
    ) async {
      await tester.pumpWidget(_createWidget());

      final state = tester.state<VehicleDocumentsFieldState>(
        find.byType(VehicleDocumentsField),
      );

      // An untouched starter row is optional.
      expect(state.validate(), isTrue);
      expect(state.drafts, isEmpty);

      // Once the admin starts filling it in, file and named-type expiry are
      // both required before the vehicle is created.
      await tester.enterText(
        find.byKey(const Key('vehicle-document-number-0')),
        'INS-2026-001',
      );
      expect(state.validate(), isFalse);
      await tester.pump();

      expect(find.textContaining('Upload a document file.'), findsOneWidget);
      expect(
        find.textContaining('Expiry date is required for registration.'),
        findsOneWidget,
      );
      expect(state.drafts, isEmpty);
    });

    testWidgets('adds and removes document rows', (tester) async {
      await tester.pumpWidget(_createWidget());

      final addButton = find.byKey(const Key('vehicle-document-add-button'));
      await tester.ensureVisible(addButton);
      await tester.tap(addButton);
      await tester.pump();

      expect(find.byKey(const Key('vehicle-document-type-0')), findsOneWidget);
      expect(find.byKey(const Key('vehicle-document-type-1')), findsOneWidget);

      final removeButton = find.byKey(const Key('vehicle-document-remove-1'));
      await tester.ensureVisible(removeButton);
      await tester.tap(removeButton);
      await tester.pump();

      expect(find.byKey(const Key('vehicle-document-type-1')), findsNothing);
    });

    test('draft payload follows the vehicle document contract', () {
      const draft = VehicleDocumentDraft(
        uploadId: 'ticket-1',
        documentType: 'INSURANCE',
        documentNumber: '',
        issueDate: '',
        expiryDate: '2026-12-31',
        notes: '',
        fileName: 'insurance.pdf',
      );

      expect(draft.toPayload(), <String, dynamic>{
        'uploadId': 'ticket-1',
        'documentType': 'INSURANCE',
        'expiryDate': '2026-12-31',
      });
    });
  });
}
