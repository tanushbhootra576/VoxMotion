import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class HazardCalculator {
  static const double _gasBaseline = 100.0;

  /// Computes Environmental Hazard Index (EHI) in percent [0..100].
  ///
  /// Formula from the specification:
  /// H = (0.35 * max(0, (Temp - 25) / 25))
  ///   + (0.45 * max(0, (Gas - 100) / 200))
  ///   + (1.0 * Fire)
  ///
  /// Then clamp H into [0, 1] and multiply by 100.
  static double computePercent({
    required double temperature,
    required double gas,
    required bool fire,
  }) {
    final tempComponent = 0.35 * _positive((temperature - 25.0) / 25.0);
    final gasComponent = 0.45 * _positive((gas - _gasBaseline) / 200.0);
    final fireComponent = fire ? 1.0 : 0.0;

    final h = (tempComponent + gasComponent + fireComponent).clamp(0.0, 1.0);
    return h * 100.0;
  }

  /// Functional accent coding used by tactical UI.
  static Color severityColor(double ehiPercent) {
    if (ehiPercent <= 30.0) return AppTheme.safeGreen;
    if (ehiPercent <= 70.0) return AppTheme.warningOrange;
    return AppTheme.criticalCrimson;
  }

  static double _positive(double value) => value < 0.0 ? 0.0 : value;
}
