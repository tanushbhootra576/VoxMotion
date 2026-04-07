import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class PanelBox extends StatelessWidget {
  const PanelBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: const BoxDecoration(
        color: AppTheme.panel,
        borderRadius: BorderRadius.all(AppTheme.panelRadius),
        border: Border.fromBorderSide(BorderSide(color: AppTheme.border, width: 1)),
      ),
      child: child,
    );
  }
}
