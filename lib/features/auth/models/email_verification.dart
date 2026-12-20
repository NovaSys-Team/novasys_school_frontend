enum EmailVerificationPurpose { registration, passwordRecovery }

enum ProfileRole { parent, driver }

class EmailVerification {
  const EmailVerification({
    required this.email,
    required this.purpose,
    this.name = '',
  });

  final String email;
  final EmailVerificationPurpose purpose;
  final String name;
}
