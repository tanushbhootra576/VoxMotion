class SensorPacket {
  final double distance;
  final double gas;
  final bool fire;
  final double temp;
  final double hum;
  final int rssi;

  const SensorPacket({
    required this.distance,
    required this.gas,
    required this.fire,
    required this.temp,
    required this.hum,
    required this.rssi,
  });

  const SensorPacket.zero()
      : distance = 0,
        gas = 0,
        fire = false,
        temp = 0,
        hum = 0,
        rssi = 0;

  SensorPacket copyWith({
    double? distance,
    double? gas,
    bool? fire,
    double? temp,
    double? hum,
    int? rssi,
  }) {
    return SensorPacket(
      distance: distance ?? this.distance,
      gas: gas ?? this.gas,
      fire: fire ?? this.fire,
      temp: temp ?? this.temp,
      hum: hum ?? this.hum,
      rssi: rssi ?? this.rssi,
    );
  }
}
