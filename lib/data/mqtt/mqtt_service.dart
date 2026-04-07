import 'dart:async';
import 'dart:developer';
import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_browser_client.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

class MqttService {
  MqttClient? _client;

  final StreamController<String> _sensorPayloads = StreamController<String>.broadcast();
  final StreamController<String> _radarPayloads = StreamController<String>.broadcast();

  Stream<String> get sensorPayloads => _sensorPayloads.stream;
  Stream<String> get radarPayloads => _radarPayloads.stream;

  Future<bool> connect({
    required String broker,
    required int nativePort,
    required String clientId,
    required String sensorsTopic,
    required String radarTopic,
    void Function()? onDisconnected,
  }) async {
    _client?.disconnect();

    // Native uses TCP MQTT on 1883; web must use secure websocket endpoint.
    final MqttClient client = kIsWeb
        ? MqttBrowserClient('wss://$broker/mqtt', clientId)
        : MqttServerClient(broker, clientId);

    _client = client;
    _client!.port = kIsWeb ? 8084 : nativePort;
    _client!.keepAlivePeriod = 20;
    _client!.logging(on: false);
    _client!.onDisconnected = onDisconnected;

    final connectMessage = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .startClean()
        .withWillQos(MqttQos.atLeastOnce);

    _client!.connectionMessage = connectMessage;

    try {
      await _client!.connect();
    } catch (e) {
      log('MQTT connect exception: $e');
      _client!.disconnect();
      return false;
    }

    if (_client!.connectionStatus?.state != MqttConnectionState.connected) {
      _client!.disconnect();
      return false;
    }

    _client!.subscribe(sensorsTopic, MqttQos.atMostOnce);
    _client!.subscribe(radarTopic, MqttQos.atMostOnce);

    _client!.updates!.listen((batch) {
      if (batch.isEmpty) return;
      final item = batch.first;
      final message = item.payload as MqttPublishMessage;
      final payload = MqttPublishPayload.bytesToStringAsString(message.payload.message);

      if (item.topic == sensorsTopic) {
        _sensorPayloads.add(payload);
      } else if (item.topic == radarTopic) {
        _radarPayloads.add(payload);
      }
    });

    return true;
  }

  void publishText({required String topic, required String payload}) {
    if (_client == null || _client!.connectionStatus?.state != MqttConnectionState.connected) {
      return;
    }
    final builder = MqttClientPayloadBuilder()..addString(payload);
    _client!.publishMessage(topic, MqttQos.atMostOnce, builder.payload!);
  }

  void disconnect() {
    _client?.disconnect();
  }

  void dispose() {
    _sensorPayloads.close();
    _radarPayloads.close();
    _client?.disconnect();
  }
}
