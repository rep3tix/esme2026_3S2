import 'dart:async';
import 'dart:math';

import 'package:esme26/data/models/detection.dart';
import 'package:esme26/data/models/sensor.dart';
import 'package:flutter/foundation.dart';

/// Niveau de menace global du site.
enum ThreatLevel {
  normal('Normal', 'Aucun drone suspect dans la zone'),
  vigilance('Vigilance', 'Drone détecté hors de la zone protégée'),
  alerte('Alerte', 'Drone dans la zone protégée');

  final String label;
  final String description;
  const ThreatLevel(this.label, this.description);
}

/// Simule le système de détection anti-drone.
///
/// À remplacer plus tard par la vraie source de données (API, WebSocket,
/// MQTT…) : l'interface n'utilise que les getters et méthodes publiques.
class DroneSimulator extends ChangeNotifier {
  /// Portée des capteurs, en mètres.
  static const double maxRange = 5000;

  /// Rayon de la zone protégée, en mètres.
  static const double protectedRadius = 1000;

  /// Accélère le temps pour que la démo soit vivante.
  static const double timeScale = 5;

  static const _droneTypes = [
    'DJI Mavic 3',
    'DJI Mini 4 Pro',
    'DJI Matrice 300',
    'Parrot Anafi',
    'Autel EVO II',
    'Inconnu (FPV)',
  ];

  final Random _random;
  final Duration tickInterval;
  final List<Detection> _detections = [];
  final List<Sensor> sensors;
  final _newDetections = StreamController<Detection>.broadcast();

  Timer? _timer;
  int _nextId = 1;

  DroneSimulator({
    Random? random,
    this.tickInterval = const Duration(seconds: 2),
  })  : _random = random ?? Random(),
        sensors = [
          Sensor(id: 'S1', name: 'Radar Nord', type: SensorType.radar,
              online: true, battery: 1, lastSeen: DateTime.now()),
          Sensor(id: 'S2', name: 'Antenne RF Est', type: SensorType.radioFrequence,
              online: true, battery: 0.86, lastSeen: DateTime.now()),
          Sensor(id: 'S3', name: 'Caméra PTZ Sud', type: SensorType.camera,
              online: true, battery: 0.64, lastSeen: DateTime.now()),
          Sensor(id: 'S4', name: 'Micro Ouest', type: SensorType.acoustique,
              online: true, battery: 0.41, lastSeen: DateTime.now()),
        ];

  // ---------- Lecture ----------

  /// Toutes les détections de la session, la plus récente en premier.
  List<Detection> get detections => _detections.reversed.toList();

  /// Drones encore à portée des capteurs.
  List<Detection> get activeDetections =>
      detections.where((d) => d.inRange).toList();

  /// Détections que personne n'a encore traitées.
  int get pendingCount =>
      _detections.where((d) => d.status == DetectionStatus.nouvelle).length;

  int get onlineSensorCount => sensors.where((s) => s.online).length;

  /// Émet chaque nouveau drone détecté (pour les notifications).
  Stream<Detection> get newDetections => _newDetections.stream;

  ThreatLevel get threatLevel {
    final threats = _detections.where((d) => d.isThreat);
    if (threats.isEmpty) return ThreatLevel.normal;
    final inZone = threats.any((d) =>
        d.distance <= protectedRadius || d.status == DetectionStatus.menace);
    return inZone ? ThreatLevel.alerte : ThreatLevel.vigilance;
  }

  // ---------- Cycle de vie ----------

  bool get isRunning => _timer != null;

  void start() {
    _timer ??= Timer.periodic(tickInterval, (_) => tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    stop();
    _newDetections.close();
    super.dispose();
  }

  // ---------- Simulation ----------

  double _between(double min, double max) =>
      min + _random.nextDouble() * (max - min);

  /// Avance la simulation d'un pas.
  void tick() {
    final seconds = tickInterval.inMilliseconds / 1000 * timeScale;

    for (final d in _detections.where((d) => d.inRange)) {
      d.heading = (d.heading + _between(-8, 8)) % 360;
      final rad = d.heading * pi / 180;
      d.x += d.speed * seconds * sin(rad);
      d.y += d.speed * seconds * cos(rad);
      d.altitude = (d.altitude + _between(-5, 5)).clamp(10.0, 400.0);
      if (d.distance > maxRange) d.inRange = false;
    }

    final now = DateTime.now();
    for (final s in sensors) {
      if (_random.nextDouble() < 0.01) s.online = !s.online;
      if (s.online) {
        s.lastSeen = now;
        s.battery = (s.battery - 0.001).clamp(0.0, 1.0);
      }
    }

    final shouldSpawn = _detections.isEmpty ||
        (activeDetections.length < 4 && _random.nextDouble() < 0.2);
    if (shouldSpawn) spawn();

    notifyListeners();
  }

  /// Fait apparaître un nouveau drone au bord de la zone surveillée.
  /// Renvoie null si aucun capteur n'est en ligne.
  Detection? spawn() {
    final online = sensors.where((s) => s.online).toList();
    if (online.isEmpty) return null;

    final angle = _random.nextDouble() * 2 * pi;
    final distance = _between(3200, 4800);
    final towardCenter = (angle * 180 / pi + 180) % 360;

    final detection = Detection(
      id: _nextId++,
      droneType: _droneTypes[_random.nextInt(_droneTypes.length)],
      sensorName: online[_random.nextInt(online.length)].name,
      detectedAt: DateTime.now(),
      confidence: _between(0.6, 0.99),
      x: distance * sin(angle),
      y: distance * cos(angle),
      altitude: _between(30, 150),
      speed: _between(5, 18),
      heading: (towardCenter + _between(-35, 35)) % 360,
    );

    _detections.add(detection);
    _newDetections.add(detection);
    notifyListeners();
    return detection;
  }

  /// Classe une détection (menace, ami, fausse alerte).
  void acknowledge(Detection detection, DetectionStatus status, String by) {
    detection.status = status;
    detection.acknowledgedBy = by;
    detection.acknowledgedAt = DateTime.now();
    notifyListeners();
  }
}
