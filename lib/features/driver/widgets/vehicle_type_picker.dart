import 'package:flutter/material.dart';

import '../models/verification.dart';

class VehicleTypePicker extends StatelessWidget {
  const VehicleTypePicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final VehicleType selected;
  final ValueChanged<VehicleType> onChanged;

  static const _teal = Color(0xFF0A7C70);
  static const _ink = Color(0xFF0F2A29);
  static const _border = Color(0xFFDCE5E3);

  static const _labels = {
    VehicleType.schoolVan: 'School van',
    VehicleType.miniBus: 'Mini-bus',
    VehicleType.bus: 'Bus',
  };

  @override
  Widget build(BuildContext context) => Row(
    children: VehicleType.values.map((type) {
      final isSelected = type == selected;
      return Expanded(
        child: Padding(
          padding: EdgeInsets.only(
            left: type == VehicleType.schoolVan ? 0 : 5,
            right: type == VehicleType.bus ? 0 : 5,
          ),
          child: Material(
            color: isSelected ? _teal : Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onChanged(type),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: isSelected ? null : Border.all(color: _border),
                ),
                child: Center(
                  child: Text(
                    _labels[type]!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : _ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }).toList(),
  );
}
