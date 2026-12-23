import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../controllers/auth_validation.dart';
import '../controllers/demo_auth_controller.dart';
import '../models/email_verification.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/busy_label.dart';

class CompleteProfilePage extends StatefulWidget {
  const CompleteProfilePage({super.key, required this.details});

  final EmailVerification details;

  @override
  State<CompleteProfilePage> createState() => _CompleteProfilePageState();
}

class _CompleteProfilePageState extends State<CompleteProfilePage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.details.name);
  final _mobile = TextEditingController();
  ProfileRole _role = ProfileRole.parent;
  Uint8List? _photo;
  bool _pickingPhoto = false;

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _choosePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              title: const Text('Cancel'),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _pickingPhoto = true);

    try {
      final photo = await demoAuth.pickProfilePhoto(source);
      if (mounted && photo != null) setState(() => _photo = photo);
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open a photo. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  bool _saving = false;

  /// Google sign-up: the name and email come from Google and cannot be
  /// changed here, and the mobile number is not asked for, because
  /// POST /api/auth/google does not take one (it would be lost).
  bool get _viaGoogle => widget.details.viaGoogle;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final error = _viaGoogle
        ? await demoAuth.completeGoogleProfile(
            GoRouter.of(context),
            role: _role,
            photo: _photo,
          )
        : await demoAuth.completeProfile(
            GoRouter.of(context),
            widget.details,
            name: _name.text,
            mobile: _mobile.text,
            role: _role,
            photo: _photo,
          );
    if (!mounted) return;
    setState(() => _saving = false);
    if (error == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error)));
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AuthHeading('Complete your profile'),
          const SizedBox(height: 20),
          Row(
            children: [
              CircleAvatar(
                radius: 38,
                backgroundColor: authTint,
                foregroundImage: _photo == null ? null : MemoryImage(_photo!),
                child: const Icon(Icons.photo_camera_outlined, color: authTeal),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: TextButton.icon(
                  onPressed: _pickingPhoto ? null : _choosePhoto,
                  icon: Icon(_photo == null ? Icons.add : Icons.edit_outlined),
                  label: Text(
                    _photo == null ? 'Add photo (optional)' : 'Change photo',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: _name,
            readOnly: _viaGoogle,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Full name'),
            // A Google name cannot be edited here, so it must not block saving.
            validator: _viaGoogle ? null : AuthValidation.name,
          ),
          const SizedBox(height: 16),
          TextFormField(
            readOnly: true,
            initialValue: widget.details.email,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          if (!_viaGoogle) ...[
            const SizedBox(height: 16),
            TextFormField(
              controller: _mobile,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Mobile number (optional)',
              ),
              validator: AuthValidation.mobile,
            ),
          ],
          const SizedBox(height: 20),
          const Text(
            'I am a',
            style: TextStyle(color: authInk, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          RadioGroup<ProfileRole>(
            groupValue: _role,
            onChanged: (role) {
              if (role != null) setState(() => _role = role);
            },
            child: Column(
              children: [
                _roleTile(ProfileRole.parent, 'Parent', Icons.family_restroom),
                const SizedBox(height: 8),
                _roleTile(
                  ProfileRole.driver,
                  'Driver',
                  Icons.directions_bus_outlined,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _pickingPhoto || _saving ? null : _save,
            child: BusyLabel(
              busy: _saving,
              label: 'Save profile',
              busyLabel: 'Saving profile…',
            ),
          ),
        ],
      ),
    ),
  );

  Widget _roleTile(ProfileRole role, String label, IconData icon) => Material(
    color: _role == role ? authTint : Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: _role == role ? authTeal : authBorder),
    ),
    child: RadioListTile<ProfileRole>(
      value: role,
      title: Text(label),
      secondary: Icon(icon, color: authTeal),
    ),
  );
}
