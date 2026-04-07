import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/hazard_calculator.dart';
import '../models/radar_point.dart';
import '../state/dashboard_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/dpad_control.dart';
import '../widgets/panel_box.dart';
import '../widgets/radar_painter.dart';
import '../widgets/voice_command_button.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Column(
            children: [
              TopStrip(),
              SizedBox(height: 12),
              Expanded(child: MainGrid()),
            ],
          ),
        ),
      ),
    );
  }
}

class TopStrip extends ConsumerWidget {
  const TopStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final linkStatus = ref.watch(linkStatusProvider);
    final ehi = ref.watch(ehiProvider);
    final ehiColor = HazardCalculator.severityColor(ehi);
    final online = linkStatus == LinkStatus.online;

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: AppTheme.panel,
        borderRadius: BorderRadius.all(AppTheme.panelRadius),
        border: Border.fromBorderSide(BorderSide(color: AppTheme.border, width: 1)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 520;
          final title = narrow ? 'VOXMOTION' : 'VOXMOTION CMD TERM';
          final ehiLabel = narrow ? 'EHI ${ehi.toStringAsFixed(1)}%' : 'EHI HAZARD INDEX ${ehi.toStringAsFixed(1)}%';
          final linkLabel = narrow ? (online ? 'ON' : 'OFF') : (online ? 'LINK: ONLINE' : 'LINK: OFFLINE');

          return Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                ),
              ),
              SizedBox(width: narrow ? 8 : 16),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      ehiLabel,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.metricTextStyle(fontSize: 11, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      minHeight: 8,
                      value: ehi / 100,
                      backgroundColor: const Color(0xFF141821),
                      valueColor: AlwaysStoppedAnimation<Color>(ehiColor),
                    ),
                  ],
                ),
              ),
              SizedBox(width: narrow ? 8 : 16),
              Container(
                width: 8,
                height: 8,
                color: online ? AppTheme.safeGreen : AppTheme.criticalCrimson,
              ),
              const SizedBox(width: 6),
              Text(
                linkLabel,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
              ),
            ],
          );
        },
      ),
    );
  }
}

class MainGrid extends StatelessWidget {
  const MainGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final compact = width < 980;

    if (compact) {
      return const SingleChildScrollView(
        child: Column(
          children: [
            TelemetryPanel(compact: true),
            SizedBox(height: 12),
            RadarPanel(compact: true),
            SizedBox(height: 12),
            TacticalControlPanel(),
          ],
        ),
      );
    }

    return const Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 3, child: TelemetryPanel(compact: false)),
        SizedBox(width: 12),
        Expanded(flex: 5, child: RadarPanel(compact: false)),
        SizedBox(width: 12),
        Expanded(flex: 3, child: TacticalControlPanel()),
      ],
    );
  }
}

class TelemetryPanel extends ConsumerWidget {
  const TelemetryPanel({super.key, required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sensors = ref.watch(sensorsProvider);
    final gasHistory = ref.watch(gasSeriesProvider);

    return PanelBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'TELEMETRY & ENVIRONMENT',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          _TelemetryRow(label: 'TEMP', value: '${sensors.temp.toStringAsFixed(1)} C'),
          _TelemetryRow(label: 'HUM', value: '${sensors.hum.toStringAsFixed(1)} %'),
          _TelemetryRow(label: 'GAS', value: '${sensors.gas.toStringAsFixed(1)} PPM'),
          _TelemetryRow(label: 'DIST', value: '${sensors.distance.toStringAsFixed(1)} CM'),
          _TelemetryRow(label: 'FIRE', value: sensors.fire ? '1' : '0'),
          const SizedBox(height: 10),
          const CommsDiagnosticsPanel(),
          const SizedBox(height: 12),
          if (compact)
            SizedBox(height: 220, child: GasChart(gasHistory: gasHistory))
          else
            Expanded(child: GasChart(gasHistory: gasHistory)),
        ],
      ),
    );
  }
}

class GasChart extends StatelessWidget {
  const GasChart({super.key, required this.gasHistory});

  final List<double> gasHistory;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF141821),
        borderRadius: BorderRadius.all(AppTheme.panelRadius),
        border: Border.fromBorderSide(BorderSide(color: AppTheme.border, width: 1)),
      ),
      padding: const EdgeInsets.all(8),
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: gasHistory.isEmpty ? 1 : (gasHistory.length - 1).toDouble(),
          minY: 0,
          maxY: _maxY(gasHistory),
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 50,
            getDrawingHorizontalLine: (_) => const FlLine(color: AppTheme.border, strokeWidth: 1),
          ),
          titlesData: const FlTitlesData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: gasHistory
                  .asMap()
                  .entries
                  .map((e) => FlSpot(e.key.toDouble(), e.value))
                  .toList(growable: false),
              isCurved: false,
              color: AppTheme.warningOrange,
              barWidth: 2,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(show: false),
            ),
          ],
        ),
      ),
    );
  }

  static double _maxY(List<double> values) {
    if (values.isEmpty) return 300;
    final max = values.reduce((a, b) => a > b ? a : b);
    return max < 200 ? 200 : max + 20;
  }
}

class _TelemetryRow extends StatelessWidget {
  const _TelemetryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
          Text(value, style: AppTheme.metricTextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}

class CommsDiagnosticsPanel extends ConsumerWidget {
  const CommsDiagnosticsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sensors = ref.watch(sensorsProvider);
    final latencyMs = ref.watch(latencyMsProvider);
    final ttcSeconds = ref.watch(ttcSecondsProvider);

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: const BoxDecoration(
        color: Color(0xFF141821),
        borderRadius: BorderRadius.all(AppTheme.panelRadius),
        border: Border.fromBorderSide(BorderSide(color: AppTheme.border, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'COMMS DIAGNOSTICS',
            style: TextStyle(fontSize: 11, color: AppTheme.textSecondary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          _TelemetryRow(label: 'UPLINK RSSI', value: _formatRssi(sensors.rssi)),
          _TelemetryRow(label: 'PING', value: '$latencyMs ms'),
          _TelemetryRow(label: 'TTC', value: _formatTtc(ttcSeconds)),
        ],
      ),
    );
  }

  String _formatRssi(int rssi) {
    if (rssi == 0) return 'N/A';
    return '${rssi > 0 ? -rssi : rssi} dBm';
  }

  String _formatTtc(int? seconds) {
    if (seconds == null) return 'N/A';
    final min = seconds ~/ 60;
    final sec = seconds % 60;
    return '${min.toString().padLeft(2, '0')}m ${sec.toString().padLeft(2, '0')}s';
  }
}

class RadarPanel extends ConsumerWidget {
  const RadarPanel({super.key, required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final points = ref.watch(radarPointsProvider);
    final controller = ref.read(dashboardProvider.notifier);

    return PanelBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'AVIATION RADAR',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          if (compact)
            SizedBox(height: 320, child: RadarCanvas(points: points))
          else
            Expanded(child: RadarCanvas(points: points)),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: ElevatedButton(
              onPressed: controller.initiateSweep,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF161922),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(AppTheme.panelRadius),
                  side: BorderSide(color: AppTheme.border, width: 1),
                ),
              ),
              child: Text('[ INITIATE SWEEP ]', style: AppTheme.metricTextStyle(fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }
}

class RadarCanvas extends StatelessWidget {
  const RadarCanvas({super.key, required this.points});

  final List<RadarPoint> points;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF141821),
        borderRadius: BorderRadius.all(AppTheme.panelRadius),
        border: Border.fromBorderSide(BorderSide(color: AppTheme.border, width: 1)),
      ),
      child: CustomPaint(
        painter: RadarPainter(points: points),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class TacticalControlPanel extends ConsumerWidget {
  const TacticalControlPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(dashboardProvider.notifier);
    final logCount = ref.watch(blackboxCountProvider);

    return PanelBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'TACTICAL CONTROL',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Center(
            child: DPadControl(
              onCommandDown: controller.sendControl,
              onCommandUp: () => controller.sendControl('stop'),
            ),
          ),
          const SizedBox(height: 12),
          VoiceCommandButton(onCommand: controller.sendControl),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: ElevatedButton(
              onPressed: controller.exportLogCsv,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF161922),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(AppTheme.panelRadius),
                  side: BorderSide(color: AppTheme.border, width: 1),
                ),
              ),
              child: Text(
                '[ EXPORT LOG (.CSV) ]',
                style: AppTheme.metricTextStyle(fontSize: 12),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'ENTRIES: $logCount',
            textAlign: TextAlign.right,
            style: AppTheme.metricTextStyle(fontSize: 11, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}
