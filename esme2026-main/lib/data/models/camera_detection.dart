import 'dart:ui';

/// Un objet détecté par l'IA de la Raspberry Pi dans l'image de la caméra.
///
/// Format JSON envoyé par la Pi (coordonnées normalisées entre 0 et 1,
/// origine en haut à gauche de l'image) :
/// ```json
/// {"label": "drone", "confidence": 0.91,
///  "box": {"x": 0.42, "y": 0.31, "w": 0.08, "h": 0.06}}
/// ```
class CameraDetection {
  final String label;
  final double confidence;

  /// Cadre de l'objet, en fraction de la taille de l'image.
  final Rect box;

  CameraDetection({
    required this.label,
    required this.confidence,
    required this.box,
  });

  factory CameraDetection.fromJson(Map<String, dynamic> json) {
    final box = json['box'] as Map<String, dynamic>;
    double v(String key) => (box[key] as num).toDouble().clamp(0.0, 1.0);
    return CameraDetection(
      label: json['label'] as String? ?? 'objet',
      confidence: (json['confidence'] as num? ?? 0).toDouble(),
      box: Rect.fromLTWH(v('x'), v('y'), v('w'), v('h')),
    );
  }
}

/// Réponse complète de `GET /api/detections`.
class CameraDetectionsResponse {
  final List<CameraDetection> detections;
  final Size? frameSize;
  final double? fps;
  final String? model;

  CameraDetectionsResponse({
    required this.detections,
    this.frameSize,
    this.fps,
    this.model,
  });

  factory CameraDetectionsResponse.fromJson(Map<String, dynamic> json) {
    final frame = json['frame'] as Map<String, dynamic>?;
    return CameraDetectionsResponse(
      detections: (json['detections'] as List? ?? [])
          .cast<Map<String, dynamic>>()
          .map(CameraDetection.fromJson)
          .toList(),
      frameSize: frame == null
          ? null
          : Size((frame['width'] as num).toDouble(),
              (frame['height'] as num).toDouble()),
      fps: (json['fps'] as num?)?.toDouble(),
      model: json['model'] as String?,
    );
  }
}
