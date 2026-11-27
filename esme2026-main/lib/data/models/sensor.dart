enum SensorType {
  radar('Radar'),
  radioFrequence('Radiofréquence'),
  camera('Caméra'),
  acoustique('Acoustique');

  final String label;
  const SensorType(this.label);
}

/// Un capteur du système de détection.
class Sensor {
  final String id;
  final String name;
  final SensorType type;
  bool online;

  /// Niveau de batterie entre 0 et 1.
  double battery;
  DateTime lastSeen;

  Sensor({
    required this.id,
    required this.name,
    required this.type,
    required this.online,
    required this.battery,
    required this.lastSeen,
  });
}
