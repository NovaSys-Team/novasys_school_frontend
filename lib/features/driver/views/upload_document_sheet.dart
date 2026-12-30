import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../controllers/verification_controller.dart';
import '../models/verification.dart';

class UploadDocumentSheet extends StatelessWidget {
  const UploadDocumentSheet({super.key, required this.doc});

  final RequiredDocument doc;

  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _soft = Color(0xFFEEF2F1);
  static const _border = Color(0xFFDCE5E3);
  static const _teal = Color(0xFF0A7C70);
  static const _greenSoft = Color(0xFFE5F6EC);

  Future<void> _pickAndUpload(BuildContext context, ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 2000,
      );
    } on PlatformException catch (e) {
      // Swallowing this made a refused camera or gallery permission look
      // exactly like the driver changing their mind, so nothing happened
      // and nothing explained why.
      navigator.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(_pickerMessage(e))));
      return;
    }
    if (file == null) {
      // Genuinely cancelled: say nothing.
      navigator.pop();
      return;
    }
    navigator.pop();
    final ok = await verificationController.uploadDocument(doc.id, file);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '${doc.name} uploaded.'
              : verificationController.error ?? 'Upload failed.',
        ),
      ),
    );
  }

  /// Turns a picker failure into something a driver can act on. The codes are
  /// the ones image_picker reports on Android and iOS.
  static String _pickerMessage(PlatformException e) => switch (e.code) {
    'camera_access_denied' =>
      'NovaSys needs camera access. Turn it on in your phone settings.',
    'photo_access_denied' =>
      'NovaSys needs access to your photos. Turn it on in your phone settings.',
    _ => 'Could not open that. Please try again.',
  };

  void _pdfComingSoon(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('PDF uploads coming soon.')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    padding: const EdgeInsets.all(20),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 4),
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: _border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upload ${doc.name.toLowerCase()}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      doc.meta,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: _muted,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: _soft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, size: 16, color: _ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _UploadOption(
            iconBg: _greenSoft,
            iconColor: _teal,
            icon: Icons.photo_camera_outlined,
            title: 'Take a photo',
            subtitle: 'Camera opens with document frame guide',
            onTap: () => _pickAndUpload(context, ImageSource.camera),
          ),
          const SizedBox(height: 14),
          _UploadOption(
            iconBg: const Color(0xFFEEEBFA),
            iconColor: const Color(0xFF5A3DD4),
            icon: Icons.image_outlined,
            title: 'Choose from gallery',
            // 5 MB, matching UploadRules.MAX_BYTES on the backend. Promising
            // 10 MB here only meant the upload was refused after the wait.
            subtitle: 'JPG or PNG, up to 5 MB each',
            onTap: () => _pickAndUpload(context, ImageSource.gallery),
          ),
          const SizedBox(height: 14),
          _UploadOption(
            iconBg: const Color(0xFFFFEDE6),
            iconColor: const Color(0xFFC94A28),
            icon: Icons.description_outlined,
            title: 'Choose a PDF file',
            subtitle: 'Up to 5 MB',
            onTap: () => _pdfComingSoon(context),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8EC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 16, color: Color(0xFF8A5A00)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    // Says only what is true. The files are not encrypted at
                    // rest, so do not tell the driver they are.
                    'Make sure all four corners are visible and text is '
                    'readable. Only you and the admin reviewing your account '
                    'can open these files.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF8A5A00),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _UploadOption extends StatelessWidget {
  const _UploadOption({
    required this.iconBg,
    required this.iconColor,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color iconBg;
  final Color iconColor;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _bg = Color(0xFFF4F8F7);
  static const _border = Color(0xFFDCE5E3);

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: _muted,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, size: 16, color: _muted),
        ],
      ),
    ),
  );
}
