import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../data/mqtt/mqtt_service.dart';
import '../domain/hazard_calculator.dart';
import '../models/radar_point.dart';
import '../models/sensor_packet.dart';

const String mqttBroker = 'broker.emqx.io';
const int mqttPort = 1883;
const String topicSensors = 'smartbot/sensors';
const String topicRadar = 'smartbot/radar';
const String topicControl = 'smartbot/control';

enum LinkStatus { offline, connecting, online }

class BlackboxLogEntry {
  final DateTime timestamp;
  final SensorPacket sensor;
  final int latencyMs;
  final double ehiPercent;
  final int? ttcSeconds;
  final double? radarAngle;
  final double? radarDistance;

  const BlackboxLogEntry({
    required this.timestamp,
    required this.sensor,
    required this.latencyMs,
    required this.ehiPercent,
    required this.ttcSeconds,
    this.radarAngle,
    this.radarDistance,
  });
}

class _GasSample {
  final DateTime time;
  final double value;

  const _GasSample(this.time, this.value);
}

class DashboardState {
  final LinkStatus linkStatus;
  final SensorPacket sensors;
  final List<double> gasSeries;
  final List<RadarPoint> radarPoints;
  final int latencyMs;
  final int? ttcSeconds;
  final int blackboxCount;

  const DashboardState({
    required this.linkStatus,
    required this.sensors,
    required this.gasSeries,
    required this.radarPoints,
    required this.latencyMs,
    required this.ttcSeconds,
    required this.blackboxCount,
  });

  const DashboardState.initial()
      : linkStatus = LinkStatus.offline,
        sensors = const SensorPacket.zero(),
        gasSeries = const [],
        radarPoints = const [],
        latencyMs = 0,
        ttcSeconds = null,
        blackboxCount = 0;

  DashboardState copyWith({
    LinkStatus? linkStatus,
    SensorPacket? sensors,
    List<double>? gasSeries,
    List<RadarPoint>? radarPoints,
    int? latencyMs,
    int? ttcSeconds,
    bool clearTtc = false,
    int? blackboxCount,
  }) {
    return DashboardState(
      linkStatus: linkStatus ?? this.linkStatus,
      sensors: sensors ?? this.sensors,
      gasSeries: gasSeries ?? this.gasSeries,
      radarPoints: radarPoints ?? this.radarPoints,
      latencyMs: latencyMs ?? this.latencyMs,
      ttcSeconds: clearTtc ? null : (ttcSeconds ?? this.ttcSeconds),
      blackboxCount: blackboxCount ?? this.blackboxCount,
    );
  }
}

final mqttServiceProvider = Provider<MqttService>((ref) {
  final service = MqttService();
  ref.onDispose(service.dispose);
  return service;
});

final dashboardProvider = StateNotifierProvider<DashboardController, DashboardState>(
  (ref) => DashboardController(ref.read(mqttServiceProvider)),
);

// Fine-grained providers keep each panel reactive to only its own data.
final linkStatusProvider = Provider<LinkStatus>((ref) {
  return ref.watch(dashboardProvider.select((s) => s.linkStatus));
});

final sensorsProvider = Provider<SensorPacket>((ref) {
  return ref.watch(dashboardProvider.select((s) => s.sensors));
});

final gasSeriesProvider = Provider<List<double>>((ref) {
  return ref.watch(dashboardProvider.select((s) => s.gasSeries));
});

final radarPointsProvider = Provider<List<RadarPoint>>((ref) {
  return ref.watch(dashboardProvider.select((s) => s.radarPoints));
});

final latencyMsProvider = Provider<int>((ref) {
  return ref.watch(dashboardProvider.select((s) => s.latencyMs));
});

final ttcSecondsProvider = Provider<int?>((ref) {
  return ref.watch(dashboardProvider.select((s) => s.ttcSeconds));
});

final blackboxCountProvider = Provider<int>((ref) {
  return ref.watch(dashboardProvider.select((s) => s.blackboxCount));
});

final ehiProvider = Provider<double>((ref) {
  final sensors = ref.watch(sensorsProvider);
  return HazardCalculator.computePercent(
    temperature: sensors.temp,
    gas: sensors.gas,
    fire: sensors.fire,
  );
});

class DashboardController extends StateNotifier<DashboardState> {
  DashboardController(this._mqtt) : super(const DashboardState.initial()) {
    _connect();
  }

  final MqttService _mqtt;
  StreamSubscription<String>? _sensorSub;
  StreamSubscription<String>? _radarSub;
  Timer? _reconnectTimer;
  DateTime? _lastSensorMessageAt;
  final List<_GasSample> _gasWindow = [];
  final List<BlackboxLogEntry> _blackbox = [];

  Future<void> _connect() async {
    state = state.copyWith(linkStatus: LinkStatus.connecting);

    final connected = await _mqtt.connect(
      broker: mqttBroker,
      nativePort: mqttPort,
      clientId: 'voxmotion_${DateTime.now().millisecondsSinceEpoch}',
      sensorsTopic: topicSensors,
      radarTopic: topicRadar,
      onDisconnected: _onDisconnected,
    );

    if (!connected) {
      state = state.copyWith(linkStatus: LinkStatus.offline);
      _scheduleReconnect();
      return;
    }

    state = state.copyWith(linkStatus: LinkStatus.online);

    _sensorSub?.cancel();
    _radarSub?.cancel();

    _sensorSub = _mqtt.sensorPayloads.listen(_handleSensorPayload);
    _radarSub = _mqtt.radarPayloads.listen(_handleRadarPayload);
  }

  void _handleSensorPayload(String payload) {
    try {
      final map = json.decode(payload) as Map<String, dynamic>;
      final now = DateTime.now();

      final latencyMs = _lastSensorMessageAt == null
          ? 0
          : now.difference(_lastSensorMessageAt!).inMilliseconds;
      _lastSensorMessageAt = now;

      final next = state.sensors.copyWith(
        distance: (map['distance'] as num?)?.toDouble() ?? state.sensors.distance,
        gas: (map['gas'] as num?)?.toDouble() ?? state.sensors.gas,
        fire: map['fire'] == 1 || map['fire'] == true,
        temp: (map['temp'] as num?)?.toDouble() ?? state.sensors.temp,
        hum: (map['hum'] as num?)?.toDouble() ?? state.sensors.hum,
        rssi: (map['rssi'] as num?)?.toInt() ?? state.sensors.rssi,
      );

      final nextGas = List<double>.from(state.gasSeries)..add(next.gas);
      if (nextGas.length > 120) {
        nextGas.removeAt(0);
      }

      final ttcSeconds = _computeTtcSeconds(now: now, currentGas: next.gas);
      final ehi = HazardCalculator.computePercent(
        temperature: next.temp,
        gas: next.gas,
        fire: next.fire,
      );

      _appendBlackbox(
        BlackboxLogEntry(
          timestamp: now,
          sensor: next,
          latencyMs: latencyMs,
          ehiPercent: ehi,
          ttcSeconds: ttcSeconds,
        ),
      );

      state = state.copyWith(
        sensors: next,
        gasSeries: nextGas,
        latencyMs: latencyMs,
        ttcSeconds: ttcSeconds,
        blackboxCount: _blackbox.length,
      );
    } catch (_) {
      // Ignore malformed packets to keep the telemetry loop resilient.
    }
  }

  void _handleRadarPayload(String payload) {
    try {
      final map = json.decode(payload) as Map<String, dynamic>;
      final angle = (map['a'] as num?)?.toDouble();
      final distance = (map['d'] as num?)?.toDouble();
      if (angle == null || distance == null) return;

      final next = List<RadarPoint>.from(state.radarPoints)
        ..add(RadarPoint(angleDeg: angle, distanceCm: distance));
      if (next.length > 240) {
        next.removeAt(0);
      }

      _appendBlackbox(
        BlackboxLogEntry(
          timestamp: DateTime.now(),
          sensor: state.sensors,
          latencyMs: state.latencyMs,
          ehiPercent: HazardCalculator.computePercent(
            temperature: state.sensors.temp,
            gas: state.sensors.gas,
            fire: state.sensors.fire,
          ),
          ttcSeconds: state.ttcSeconds,
          radarAngle: angle,
          radarDistance: distance,
        ),
      );

      state = state.copyWith(radarPoints: next, blackboxCount: _blackbox.length);
    } catch (_) {
      // Ignore malformed radar packets.
    }
  }

  void sendControl(String command) {
    _mqtt.publishText(topic: topicControl, payload: command);
  }

  void initiateSweep() {
    state = state.copyWith(radarPoints: const []);
    sendControl('scan');
  }

  Future<void> exportLogCsv() async {
    if (_blackbox.isEmpty) return;

    final csv = StringBuffer();
    csv.writeln('timestamp,distance,gas,fire,temp,hum,rssi,latency_ms,ehi_percent,ttc_seconds,radar_angle,radar_distance');

    for (final row in _blackbox) {
      csv.writeln(
        '${row.timestamp.toIso8601String()},'
        '${row.sensor.distance.toStringAsFixed(2)},'
        '${row.sensor.gas.toStringAsFixed(2)},'
        '${row.sensor.fire ? 1 : 0},'
        '${row.sensor.temp.toStringAsFixed(2)},'
        '${row.sensor.hum.toStringAsFixed(2)},'
        '${row.sensor.rssi},'
        '${row.latencyMs},'
        '${row.ehiPercent.toStringAsFixed(2)},'
        '${row.ttcSeconds ?? ''},'
        '${row.radarAngle?.toStringAsFixed(2) ?? ''},'
        '${row.radarDistance?.toStringAsFixed(2) ?? ''}',
      );
    }

    final data = Uint8List.fromList(utf8.encode(csv.toString()));
    final file = XFile.fromData(data, mimeType: 'text/csv', name: 'voxmotion_blackbox.csv');
    await Share.shareXFiles(
      [file],
      text: 'VoxMotion mission log export',
      subject: 'VoxMotion Blackbox Log',
    );
  }

  void _onDisconnected() {
    state = state.copyWith(linkStatus: LinkStatus.offline);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), _connect);
  }

  int? _computeTtcSeconds({required DateTime now, required double currentGas}) {
    _gasWindow.add(_GasSample(now, currentGas));
    _gasWindow.removeWhere((sample) => now.difference(sample.time).inSeconds > 10);

    if (currentGas >= 200.0) {
      return 0;
    }

    if (_gasWindow.length < 2) {
      return null;
    }

    final first = _gasWindow.first;
    final last = _gasWindow.last;
    final dtSec = last.time.difference(first.time).inMilliseconds / 1000.0;
    if (dtSec <= 0) {
      return null;
    }

    final ratePpmPerSec = (last.value - first.value) / dtSec;

    // Treat near-flat and downward trends as stable.
    if (ratePpmPerSec <= 0.05) {
      return null;
    }

    final remaining = 200.0 - currentGas;
    if (remaining <= 0.0) {
      return 0;
    }

    final seconds = (remaining / ratePpmPerSec).round();
    if (seconds.isNaN || seconds.isInfinite || seconds <= 0 || seconds > 6 * 3600) {
      return null;
    }

    return seconds;
  }

  void _appendBlackbox(BlackboxLogEntry entry) {
    _blackbox.add(entry);
    if (_blackbox.length > 5000) {
      _blackbox.removeAt(0);
    }
  }

  @override
  void dispose() {
    _sensorSub?.cancel();
    _radarSub?.cancel();
    _reconnectTimer?.cancel();
    _mqtt.disconnect();
    super.dispose();
  }
}
