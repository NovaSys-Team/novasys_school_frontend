enum EmailVerificationPurpose { registration, passwordRecovery }

enum ProfileRole { parent, driver }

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
