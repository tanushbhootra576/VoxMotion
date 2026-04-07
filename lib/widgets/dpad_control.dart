import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class DPadControl extends StatelessWidget {
  const DPadControl({
    super.key,
    required this.onCommandDown,
    required this.onCommandUp,
  });

  final void Function(String command) onCommandDown;
  final VoidCallback onCommandUp;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: Column(
        children: [
          _padButton(icon: Icons.keyboard_arrow_up, command: 'forward'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _padButton(icon: Icons.keyboard_arrow_left, command: 'left')),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFF161922),
                    borderRadius: BorderRadius.all(AppTheme.panelRadius),
                    border: Border.fromBorderSide(BorderSide(color: AppTheme.border, width: 1)),
                  ),
                  alignment: Alignment.center,
                  child: const Text('STOP', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _padButton(icon: Icons.keyboard_arrow_right, command: 'right')),
            ],
          ),
          const SizedBox(height: 8),
          _padButton(icon: Icons.keyboard_arrow_down, command: 'back'),
        ],
      ),
    );
  }

  Widget _padButton({required IconData icon, required String command}) {
    return GestureDetector(
      onTapDown: (_) => onCommandDown(command),
      onTapUp: (_) => onCommandUp(),
      onTapCancel: onCommandUp,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 56,
        decoration: const BoxDecoration(
          color: Color(0xFF161922),
          borderRadius: BorderRadius.all(AppTheme.panelRadius),
          border: Border.fromBorderSide(BorderSide(color: AppTheme.border, width: 1)),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 28, color: AppTheme.textPrimary),
      ),
    );
  }
}
