import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/presign_response.dart';
import '../providers/auth_provider.dart';
import '../services/api_exception.dart';
import '../services/upload_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_avatar.dart';

enum UploadFieldVariant { document, profilePicture }

/// File uploader supporting document and circular profile picture variants.
/// Directly uploads bytes to UploadThing using presigned tickets from backend.
class UploadField extends StatefulWidget {
  final String purpose;
  final UploadFieldVariant variant;
  final String? label;
  final bool isAvatar;
  final String? initialFileUrl;
  final String? initialFileName;
  final ValueChanged<UploadedFileResult?>? onUploaded;
  final void Function(String uploadId, String fileUrl)? onUploadSuccess;
  final VoidCallback? onRemove;
  final VoidCallback? onOpen;
  final bool showRemove;
  final String? errorText;
  final ValueChanged<bool>? onUploadingStateChanged;
  final UploadService? uploadService;

  const UploadField({
    super.key,
    required this.purpose,
    this.variant = UploadFieldVariant.document,
    this.label,
    this.isAvatar = false,
    this.initialFileUrl,
    this.initialFileName,
    this.onUploaded,
    this.onUploadSuccess,
    this.onRemove,
    this.onOpen,
    this.showRemove = true,
    this.errorText,
    this.onUploadingStateChanged,
    this.uploadService,
  });

  /// Resolves the service used for presigning. The app provides one shared,
  /// auth-aware instance; the fallbacks keep standalone/test usage working.
  @visibleForTesting
  static UploadService resolveUploadService(
    BuildContext context,
    UploadService? injected,
  ) {
    T? maybeRead<T>() {
      try {
        return Provider.of<T>(context, listen: false);
      } on ProviderNotFoundException {
        return null;
      }
    }

    final provided = injected ?? maybeRead<UploadService>();
    if (provided != null) return provided;

    final auth = maybeRead<AuthProvider>();
    if (auth != null) {
      return UploadService(
        tokenGetter: () => auth.token,
        onUnauthorized: () => auth.handleSessionExpired(),
        onSlowStateChanged: (slow) => auth.setServerWakingUp(slow),
      );
    }

    return UploadService();
  }

  @override
  State<UploadField> createState() => _UploadFieldState();
}

class _UploadFieldState extends State<UploadField> {
  late final UploadService _uploadService;

  bool _isUploading = false;
  String? _currentFileName;
  String? _currentFileUrl;
  Uint8List? _previewBytes;
  String? _errorMessage;

  UploadFieldVariant get _variant =>
      widget.isAvatar ? UploadFieldVariant.profilePicture : widget.variant;

  @override
  void initState() {
    super.initState();
    _uploadService = UploadField.resolveUploadService(
      context,
      widget.uploadService,
    );
    _currentFileUrl = widget.initialFileUrl;
    _currentFileName = widget.initialFileName;
  }

  void _setUploading(bool value) {
    if (_isUploading != value) {
      setState(() => _isUploading = value);
      widget.onUploadingStateChanged?.call(value);
    }
  }

  Future<void> _pickAndUpload() async {
    _setUploading(false);
    setState(() => _errorMessage = null);

    final List<String> allowedExtensions;
    if (widget.purpose == UploadPurpose.profilePicture) {
      allowedExtensions = ['jpg', 'jpeg', 'png'];
    } else {
      allowedExtensions = ['pdf', 'jpg', 'jpeg', 'png'];
    }

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
      );

      if (files.isEmpty) {
        return;
      }

      final file = files.first;
      final bytes = await file.readAsBytes();
      final name = file.name;

      if (bytes.isEmpty) {
        setState(() => _errorMessage = 'Unable to read selected file data.');
        return;
      }

      _setUploading(true);
      setState(() {
        _currentFileName = name;
        _previewBytes = _variant == UploadFieldVariant.profilePicture
            ? bytes
            : null;
      });

      final uploadResult = await _uploadService.uploadFile(
        purpose: widget.purpose,
        fileName: name,
        bytes: bytes,
      );

      _setUploading(false);
      setState(() {
        _errorMessage = null;
        _currentFileUrl = uploadResult.fileUrl;
      });
      widget.onUploaded?.call(uploadResult);
      widget.onUploadSuccess?.call(uploadResult.uploadId, uploadResult.fileUrl);
    } on ApiException catch (e) {
      _setUploading(false);
      setState(() {
        _errorMessage = e.userFriendlyMessage;
      });
    } catch (e) {
      _setUploading(false);
      setState(() {
        _errorMessage = 'Upload failed: $e';
      });
    }
  }

  void _clearFile() {
    setState(() {
      _currentFileName = null;
      _currentFileUrl = null;
      _previewBytes = null;
      _errorMessage = null;
    });
    widget.onUploaded?.call(null);
    widget.onRemove?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (_variant == UploadFieldVariant.profilePicture) {
      return _buildProfilePictureUploader(context);
    }
    return _buildDocumentUploader(context);
  }

  Widget _buildProfilePictureUploader(BuildContext context) {
    final hasImage =
        _previewBytes != null ||
        (_currentFileUrl != null && _currentFileUrl!.isNotEmpty);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            // Base circular avatar or preview
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primaryTint,
                border: Border.all(color: AppColors.border, width: 2),
              ),
              clipBehavior: Clip.antiAlias,
              child: _previewBytes != null
                  ? Image.memory(_previewBytes!, fit: BoxFit.cover)
                  : (_currentFileUrl != null && _currentFileUrl!.isNotEmpty)
                  ? AppAvatar(
                      name: _currentFileName ?? 'Driver',
                      imageUrl: _currentFileUrl,
                      size: AvatarSize.large,
                    )
                  : const Center(
                      child: Icon(
                        Icons.person_rounded,
                        size: 48,
                        color: AppColors.primary,
                      ),
                    ),
            ),

            // Uploading progress ring
            if (_isUploading)
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.deepBlue.withAlpha(120),
                ),
                child: const Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.white,
                  ),
                ),
              ),

            // Camera / Change action overlay button
            if (!_isUploading)
              Positioned(
                right: 0,
                bottom: 0,
                child: Material(
                  color: AppColors.primary,
                  shape: const CircleBorder(),
                  elevation: 2,
                  child: InkWell(
                    onTap: _pickAndUpload,
                    customBorder: const CircleBorder(),
                    child: const Padding(
                      padding: EdgeInsets.all(AppSpacing.s8),
                      child: Icon(
                        Icons.camera_alt_rounded,
                        size: 16,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          hasImage ? 'Profile photo uploaded' : 'Upload profile photo',
          style: AppTextStyles.label.copyWith(
            fontWeight: FontWeight.w700,
            color: hasImage ? AppColors.success : AppColors.textPrimary,
          ),
        ),
        Text(
          'JPEG or PNG up to 2 MB (Required)',
          style: AppTextStyles.label.copyWith(color: AppColors.textSecondary),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(
            _errorMessage!,
            style: AppTextStyles.label.copyWith(
              color: AppColors.danger,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }

  Widget _buildDocumentUploader(BuildContext context) {
    final hasFile = _currentFileName != null && _currentFileName!.isNotEmpty;
    final displayedError = _errorMessage ?? widget.errorText;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: hasFile ? AppColors.surface : AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(
          color: hasFile ? AppColors.primary : AppColors.border,
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.label != null) ...[
            Text(
              widget.label!,
              style: AppTextStyles.label.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.s8),
          ],
          if (_isUploading) ...[
            Row(
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Uploading $_currentFileName...',
                        style: AppTextStyles.bodySmall.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      const LinearProgressIndicator(),
                    ],
                  ),
                ),
              ],
            ),
          ] else if (hasFile) ...[
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.successTint,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                  child: const Icon(
                    Icons.check_circle_outline_rounded,
                    color: AppColors.success,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _currentFileName!,
                        style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Ready to save with document',
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_currentFileUrl != null && widget.onOpen != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            key: const Key('upload-field-open-document'),
                            onPressed: widget.onOpen,
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 16,
                            ),
                            label: const Text('Open'),
                          ),
                        ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _pickAndUpload,
                  child: const Text('Replace'),
                ),
                if (widget.showRemove)
                  IconButton(
                    tooltip: 'Remove',
                    onPressed: _clearFile,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.danger,
                    ),
                  ),
              ],
            ),
          ] else ...[
            InkWell(
              onTap: _pickAndUpload,
              borderRadius: BorderRadius.circular(AppRadius.input),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.s16),
                child: Column(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint,
                        borderRadius: BorderRadius.circular(AppRadius.input),
                      ),
                      child: const Icon(
                        Icons.cloud_upload_outlined,
                        color: AppColors.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    Text(
                      'Choose a file to upload',
                      style: AppTextStyles.button.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      'PDF, JPEG, or PNG up to 5 MB',
                      style: AppTextStyles.label.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (displayedError != null) ...[
            const SizedBox(height: AppSpacing.s12),
            Container(
              padding: const EdgeInsets.all(AppSpacing.s8),
              decoration: BoxDecoration(
                color: AppColors.dangerTint,
                borderRadius: BorderRadius.circular(AppRadius.input),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.danger,
                    size: 16,
                  ),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: Text(
                      displayedError,
                      style: AppTextStyles.label.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (_errorMessage != null)
                    TextButton(
                      onPressed: _pickAndUpload,
                      child: const Text('Retry'),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
