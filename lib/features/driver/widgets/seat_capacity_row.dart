import 'package:flutter/material.dart';

class SeatCapacityRow extends StatelessWidget {
  const SeatCapacityRow({
    super.key,
    required this.capacity,
    required this.onChanged,
  });

  final int capacity;
  final ValueChanged<int> onChanged;

  static const _ink = Color(0xFF0F2A29);
  static const _muted = Color(0xFF5E6F6D);
  static const _border = Color(0xFFDCE5E3);

  void _showPicker(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) =>
          _SeatPickerSheet(current: capacity, onSelected: onChanged),
    );
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => _showPicker(context),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Seat capacity',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _muted,
              ),
            ),
          ),
          Text(
            '$capacity',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          const SizedBox(width: 4),
          const Text(
            'seats',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: _muted,
            ),
          ),
        ],
      ),
    ),
  );
}

class _SeatPickerSheet extends StatelessWidget {
  const _SeatPickerSheet({required this.current, required this.onSelected});

  final int current;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFDCE5E3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Select seat capacity',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F2A29),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 200,
            child: ListView.builder(
              itemCount: 35,
              itemBuilder: (context, index) {
                final value = index + 6;
                final selected = value == current;
                return ListTile(
                  title: Text(
                    '$value seats',
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                      color: selected
                          ? const Color(0xFF0A7C70)
                          : const Color(0xFF0F2A29),
                    ),
                  ),
                  trailing: selected
                      ? const Icon(Icons.check, color: Color(0xFF0A7C70))
                      : null,
                  onTap: () {
                    onSelected(value);
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
