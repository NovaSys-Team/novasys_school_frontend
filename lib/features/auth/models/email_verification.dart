enum EmailVerificationPurpose { registration, passwordRecovery }

enum ProfileRole {
  parent('PARENT'),
  driver('DRIVER');

  const ProfileRole(this.apiName);

  /// What the backend calls this role.
  final String apiName;
}

class EmailVerification {
  const EmailVerification({
    required this.email,
    required this.purpose,
    this.name = '',
    this.viaGoogle = false,
  });

  final String email;
  final EmailVerificationPurpose purpose;
  final String name;

  /// True when the details came from Google (no password, email already
  /// verified by Google): Complete profile then finishes with Google.
  final bool viaGoogle;
}

/// What "Set a new password" needs: the email and the 6-digit reset code
/// typed on "Check your email". The backend checks the code together with
/// the new password (POST /api/auth/reset-password).
class PasswordResetCode {
  const PasswordResetCode({required this.email, required this.code});

  final String email;
  final String code;
}
