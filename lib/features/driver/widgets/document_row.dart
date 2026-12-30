import 'package:flutter/material.dart';

import '../models/verification.dart';

class DocumentRow extends StatelessWidget {
  const DocumentRow({super.key, required this.doc, this.onUpload});

  final RequiredDocument doc;
  final VoidCallback? onUpload;

  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _teal = Color(0xFF0A7C70);
  static const _green = Color(0xFF157A40);
  static const _greenSoft = Color(0xFFE5F6EC);
  static const _soft = Color(0xFFEEF2F1);
  static const _border = Color(0xFFDCE5E3);
  static const _coral = Color(0xFFFF7A59);
  static const _rejectedColor = Color(0xFFC94A28);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _border),
    ),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: doc.done ? _greenSoft : _soft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.description_outlined,
            size: 20,
            color: doc.done ? _teal : const Color(0xFF4A5D5B),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      doc.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                  ),
                  if (doc.isNew) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 3,
                        horizontal: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _coral,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'NEW',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                doc.rejected
                    ? 'Rejected · please re-upload'
                    : doc.meta,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: doc.rejected ? _rejectedColor : _muted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (doc.done && !doc.rejected)
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check, size: 14, color: _green),
              SizedBox(width: 4),
              Text(
                'Added',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _green,
                ),
              ),
            ],
          )
        else
          ElevatedButton(
            onPressed: onUpload,
            style: ElevatedButton.styleFrom(
              backgroundColor: doc.rejected ? _rejectedColor : _teal,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.arrow_upward, size: 14),
                const SizedBox(width: 6),
                Text(
                  doc.rejected ? 'Re-upload' : 'Upload',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
