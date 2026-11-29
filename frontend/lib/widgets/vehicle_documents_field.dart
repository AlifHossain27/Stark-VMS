import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/presign_response.dart';
import '../models/vehicle_document.dart';
import '../services/upload_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'upload_field.dart';

/// A single vehicle document ready to be saved after the vehicle is created.
class VehicleDocumentDraft {
  final String uploadId;
  final String documentType;
  final String documentNumber;
  final String issueDate;
  final String expiryDate;
  final String notes;
  final String fileName;

  const VehicleDocumentDraft({
    required this.uploadId,
    required this.documentType,
    required this.documentNumber,
    required this.issueDate,
    required this.expiryDate,
    required this.notes,
    required this.fileName,
  });

  /// Body accepted by POST /api/vehicles/{vehicleId}/documents.
  /// Optional blank fields are omitted so the API sees nulls, not empty strings.
  Map<String, dynamic> toPayload() {
    return <String, dynamic>{
      'uploadId': uploadId,
      'documentType': documentType,
      if (documentNumber.isNotEmpty) 'documentNumber': documentNumber,
      if (issueDate.isNotEmpty) 'issueDate': issueDate,
      if (expiryDate.isNotEmpty) 'expiryDate': expiryDate,
      if (notes.isNotEmpty) 'notes': notes,
    };
  }
}

class _DocumentDraft {
  String documentType;
  final TextEditingController documentNumberController =
      TextEditingController();
  final TextEditingController issueDateController = TextEditingController();
  final TextEditingController expiryDateController = TextEditingController();
  final TextEditingController notesController = TextEditingController();
  String? uploadId;
  String? fileName;
  String? validationError;

  _DocumentDraft(this.documentType);

  void dispose() {
    documentNumberController.dispose();
    issueDateController.dispose();
    expiryDateController.dispose();
    notesController.dispose();
  }
}

/// Lets an admin attach several contract-supported documents while creating a
/// vehicle. Files are uploaded before submission; the resulting upload IDs are
/// sent to the document endpoint only after the vehicle itself exists.
class VehicleDocumentsField extends StatefulWidget {
  final UploadService? uploadService;

  const VehicleDocumentsField({super.key, this.uploadService});

  @override
  VehicleDocumentsFieldState createState() => VehicleDocumentsFieldState();
}

class VehicleDocumentsFieldState extends State<VehicleDocumentsField> {
  final List<_DocumentDraft> _drafts = [
    _DocumentDraft(VehicleDocument.documentTypes.first),
  ];

  /// Valid drafts only. Called by the vehicle form after validation succeeds.
  List<VehicleDocumentDraft> get drafts => _drafts
      .where((draft) => draft.uploadId != null && draft.uploadId!.isNotEmpty)
      .map(
        (draft) => VehicleDocumentDraft(
          uploadId: draft.uploadId!,
          documentType: draft.documentType,
          documentNumber: draft.documentNumberController.text.trim(),
          issueDate: draft.issueDateController.text.trim(),
          expiryDate: draft.expiryDateController.text.trim(),
          notes: draft.notesController.text.trim(),
          fileName: draft.fileName ?? '',
        ),
      )
      .toList();

  @override
  void dispose() {
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  /// Checks file, named-type expiry and date ordering before vehicle creation,
  /// so an invalid draft never leaves an orphan vehicle behind.
  bool validate() {
    var isValid = true;

    for (final draft in _drafts) {
      // The first row is a prompt, not a required document. Ignore rows the
      // admin never touched so vehicles can be registered without documents.
      if (!_hasInput(draft)) {
        draft.validationError = null;
        continue;
      }

      final errors = <String>[];
      if (draft.uploadId == null || draft.uploadId!.isEmpty) {
        errors.add('Upload a document file.');
      }

      final expiry = draft.expiryDateController.text.trim();
      final issue = draft.issueDateController.text.trim();
      final requiresExpiry = draft.documentType != 'OTHER';

      if (requiresExpiry && expiry.isEmpty) {
        errors.add(
          'Expiry date is required for ${_label(draft.documentType)}.',
        );
      }

      final parsedExpiry = DateTime.tryParse(expiry);
      final parsedIssue = DateTime.tryParse(issue);
      if (expiry.isNotEmpty && parsedExpiry == null) {
        errors.add('Expiry date must use YYYY-MM-DD.');
      }
      if (issue.isNotEmpty && parsedIssue == null) {
        errors.add('Issue date must use YYYY-MM-DD.');
      }
      if (parsedIssue != null &&
          parsedExpiry != null &&
          parsedIssue.isAfter(parsedExpiry)) {
        errors.add('Issue date cannot be after expiry date.');
      }

      draft.validationError = errors.isEmpty ? null : errors.join(' ');
      if (errors.isNotEmpty) isValid = false;
    }

    setState(() {});
    return isValid;
  }

  bool _hasInput(_DocumentDraft draft) =>
      draft.uploadId != null ||
      draft.documentNumberController.text.trim().isNotEmpty ||
      draft.issueDateController.text.trim().isNotEmpty ||
      draft.expiryDateController.text.trim().isNotEmpty ||
      draft.notesController.text.trim().isNotEmpty;

  void _addDraft() {
    setState(() {
      _drafts.add(_DocumentDraft(_nextDocumentType()));
    });
  }

  void _removeDraft(int index) {
    setState(() {
      _drafts[index].dispose();
      _drafts.removeAt(index);
    });
  }

  String _nextDocumentType() {
    for (final type in VehicleDocument.documentTypes) {
      if (type == 'OTHER') continue;
      if (!_drafts.any((draft) => draft.documentType == type)) return type;
    }
    return 'OTHER';
  }

  String _label(String documentType) =>
      documentType.replaceAll('_', ' ').toLowerCase();

  Future<void> _pickDate(
    TextEditingController controller, {
    required String key,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 365)),
      firstDate: DateTime(2000),
      lastDate: DateTime(2050),
    );
    if (picked != null && context.mounted) {
      setState(() => controller.text = DateFormat('yyyy-MM-dd').format(picked));
    }
  }

  Widget _buildDateField({
    required String key,
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool required,
  }) {
    return TextField(
      key: Key(key),
      controller: controller,
      readOnly: true,
      onTap: () => _pickDate(controller, key: key),
      decoration: InputDecoration(
        labelText: required ? '$label *' : '$label (optional)',
        hintText: hint,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
    );
  }

  Widget _buildDraftCard(int index, _DocumentDraft draft) {
    return Container(
      key: ValueKey('vehicle-document-draft-$index'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: AppSpacing.xl,
                height: AppSpacing.xl,
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                ),
                child: Center(
                  child: Text(
                    '${index + 1}',
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text('Document ${index + 1}', style: AppTextStyles.h3),
              ),
              IconButton(
                key: Key('vehicle-document-remove-$index'),
                tooltip: 'Remove document',
                icon: const Icon(Icons.close_rounded, color: AppColors.danger),
                onPressed: () => _removeDraft(index),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          UploadField(
            purpose: UploadPurpose.vehicleDocument,
            label: 'File for ${_label(draft.documentType)} *',
            uploadService: widget.uploadService,
            onUploaded: (result) {
              if (result == null) return;
              setState(() {
                draft.uploadId = result.uploadId;
                draft.fileName = result.fileName;
                draft.validationError = null;
              });
            },
            onRemove: () {
              setState(() {
                draft.uploadId = null;
                draft.fileName = null;
              });
            },
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<String>(
            key: Key('vehicle-document-type-$index'),
            initialValue: draft.documentType,
            isExpanded: true,
            items: VehicleDocument.documentTypes
                .map(
                  (type) =>
                      DropdownMenuItem(value: type, child: Text(_label(type))),
                )
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                draft.documentType = value;
                draft.validationError = null;
              });
            },
            decoration: InputDecoration(
              labelText: 'Document category *',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: Key('vehicle-document-number-$index'),
            controller: draft.documentNumberController,
            decoration: InputDecoration(
              labelText: 'Document number (optional)',
              hintText: 'e.g. INS-2026-001',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _buildDateField(
            key: 'vehicle-document-issue-date-$index',
            label: 'Issue date',
            hint: 'YYYY-MM-DD',
            controller: draft.issueDateController,
            required: false,
          ),
          const SizedBox(height: AppSpacing.md),
          _buildDateField(
            key: 'vehicle-document-expiry-date-$index',
            label: 'Expiry date',
            hint: 'YYYY-MM-DD',
            controller: draft.expiryDateController,
            required: draft.documentType != 'OTHER',
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: Key('vehicle-document-notes-$index'),
            controller: draft.notesController,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'Notes (optional)',
              hintText: 'e.g. Comprehensive cover',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.input),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          if (draft.validationError != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              draft.validationError!,
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.danger),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('vehicle-documents-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Attach the documents that come with this vehicle. Each file is '
          'uploaded immediately, then saved when the vehicle is created.',
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        for (var i = 0; i < _drafts.length; i++) ...[
          _buildDraftCard(i, _drafts[i]),
          const SizedBox(height: AppSpacing.md),
        ],
        if (_drafts.isEmpty)
          Padding(
            key: const Key('vehicle-documents-empty'),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(
              'No documents added yet.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('vehicle-document-add-button'),
            onPressed: _addDraft,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add another document'),
          ),
        ),
      ],
    );
  }
}
