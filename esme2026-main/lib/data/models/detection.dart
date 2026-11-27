import 'dart:math';

/// Statut d'une détection, choisi par l'opérateur.
enum DetectionStatus {
  nouvelle('À traiter'),
  menace('Menace confirmée'),
  ami('Drone ami'),
  fausseAlerte('Fausse alerte');

  final String label;
  const DetectionStatus(this.label);
}

/// Un drone détecté par un capteur.
///
/// La position est exprimée en mètres par rapport au centre du site
/// protégé : [x] vers l'est, [y] vers le nord.
class Detection {
  final int id;
  final String droneType;
  final String sensorName;
  final DateTime detectedAt;

  /// Indice de confiance du capteur, entre 0 et 1.
  final double confidence;

  double x;
  double y;
  double altitude; // m
  double speed; // m/s
  double heading; // degrés, 0 = nord, sens horaire

  /// Faux quand le drone est sorti de la portée des capteurs.
  bool inRange = true;

  DetectionStatus status = DetectionStatus.nouvelle;
  String? acknowledgedBy;
  DateTime? acknowledgedAt;

  Detection({
    required this.id,
    required this.droneType,
    required this.sensorName,
    required this.detectedAt,
    required this.confidence,
    required this.x,
    required this.y,
    required this.altitude,
    required this.speed,
    required this.heading,
  });

  /// Distance au centre du site, en mètres.
  double get distance => sqrt(x * x + y * y);

  /// Direction du drone vue depuis le site, en degrés (0 = nord).
  double get bearing => (atan2(x, y) * 180 / pi + 360) % 360;

  /// Ami ou fausse alerte : plus besoin de s'en occuper.
  bool get isResolved =>
      status == DetectionStatus.ami || status == DetectionStatus.fausseAlerte;

  /// Drone encore présent et pas classé comme inoffensif.
  bool get isThreat => inRange && !isResolved;
}
