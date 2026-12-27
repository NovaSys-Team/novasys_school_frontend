import 'package:flutter/material.dart';

class SetupFormCard extends StatelessWidget {
  const SetupFormCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xFFDCE5E3)),
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );
}

/// A labelled field in the driver setup flow.
///
/// Pass a [controller] for a field the driver fills in, or a [value] for one
/// they only read, such as the email they signed up with. Both look the same,
/// so the screen reads as one form.
class SetupFormField extends StatelessWidget {
  const SetupFormField({
    super.key,
    required this.label,
    this.value,
    this.controller,
    this.icon,
    this.hintText,
    this.keyboardType,
  }) : assert(
         value != null || controller != null,
         'Give a controller to type into, or a value to display.',
       );

  final String label;

  /// Shown when there is no [controller]. The field is then read-only.
  final String? value;

  /// When given, the field accepts typing.
  final TextEditingController? controller;

  final IconData? icon;
  final String? hintText;
  final TextInputType? keyboardType;

  static const _text = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: Color(0xFF0F2A29),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Color(0xFF5E6F6D),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F8F7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFDCE5E3)),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: const Color(0xFF5E6F6D)),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: controller == null
                    ? Text(value ?? '', style: _text)
                    : TextField(
                        controller: controller,
                        keyboardType: keyboardType,
                        style: _text,
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          hintText: hintText,
                          hintStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF9AAAA8),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
