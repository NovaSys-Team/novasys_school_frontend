abstract final class AuthValidation {
  static const minimumPasswordLength = 8;

  static String? name(String? value) =>
      (value ?? '').trim().isEmpty ? 'Enter your full name' : null;

  static String? email(String? value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
      ? null
      : 'Enter a valid email';

  static String? password(String? value) =>
      (value?.length ?? 0) < minimumPasswordLength
      ? 'Use at least $minimumPasswordLength characters'
      : null;

  static String? mobile(String? value) {
    final number = (value ?? '').trim().replaceAll(RegExp(r'[ ()-]'), '');
    return number.isEmpty || RegExp(r'^\+?[0-9]{7,15}$').hasMatch(number)
        ? null
        : 'Enter a valid mobile number';
  }
}
