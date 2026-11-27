import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:esme26/data/models/camera_detection.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

enum CameraConnection { connecting, connected, error }

/// Récupère l'image et les détections de la Raspberry Pi.
///
/// La Pi (voir `raspberry/camera_server.py`) expose :
///   GET /snapshot.jpg     -> dernière image JPEG de la Camera Module 3
///   GET /api/detections   -> détections de l'IA sur cette image (JSON)
///
/// Les deux sont interrogés plusieurs fois par seconde. Cette méthode
/// fonctionne pareil sur Android et dans Chrome.
class PiCameraClient extends ChangeNotifier {
  final Uri baseUrl;
  final Duration interval;
  final Duration timeout;
  final http.Client _http;

  PiCameraClient({
    required this.baseUrl,
    this.interval = const Duration(milliseconds: 150),
    this.timeout = const Duration(seconds: 3),
    http.Client? client,
  }) : _http = client ?? http.Client();

  CameraConnection state = CameraConnection.connecting;
  String? errorMessage;
  Uint8List? image;
  List<CameraDetection> detections = [];
  Size? frameSize;
  double? fps;
  String? model;
  DateTime? lastUpdate;

  Timer? _timer;
  bool _busy = false;
  bool _disposed = false;

  /// Transforme ce que l'utilisateur tape ("192.168.1.42:8000")
  /// en adresse complète ("http://192.168.1.42:8000"). Null si invalide.
  static Uri? parseAddress(String input) {
    var text = input.trim();
    if (text.isEmpty) return null;
    if (!text.contains('://')) text = 'http://$text';
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return uri.replace(path: '', query: null, fragment: null);
  }

  void start() {
    if (_timer != null) return;
    poll();
    _timer = Timer.periodic(interval, (_) => poll());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _disposed = true;
    stop();
    _http.close();
    super.dispose();
  }

  /// Une requête image + détections. Ignorée si la précédente n'est pas finie.
  Future<void> poll() async {
    if (_busy || _disposed) return;
    _busy = true;
    try {
      final responses = await Future.wait([
        _http.get(baseUrl.resolve('/snapshot.jpg')).timeout(timeout),
        _http.get(baseUrl.resolve('/api/detections')).timeout(timeout),
      ]);
      final snapshot = responses[0];
      final result = responses[1];
      if (snapshot.statusCode != 200 || result.statusCode != 200) {
        throw HttpExceptionWithCode(
            snapshot.statusCode != 200 ? snapshot.statusCode : result.statusCode);
      }

      final parsed = CameraDetectionsResponse.fromJson(
          jsonDecode(utf8.decode(result.bodyBytes)) as Map<String, dynamic>);

      image = snapshot.bodyBytes;
      detections = parsed.detections;
      frameSize = parsed.frameSize ?? frameSize;
      fps = parsed.fps;
      model = parsed.model;
      lastUpdate = DateTime.now();
      state = CameraConnection.connected;
      errorMessage = null;
    } on TimeoutException {
      _fail('La Raspberry Pi ne répond pas');
    } on HttpExceptionWithCode catch (e) {
      _fail('Erreur du serveur (code ${e.code})');
    } on FormatException {
      _fail('Réponse de la Raspberry Pi illisible');
    } catch (_) {
      _fail('Impossible de joindre la Raspberry Pi');
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _fail(String message) {
    state = CameraConnection.error;
    errorMessage = message;
    detections = [];
  }
}

class HttpExceptionWithCode implements Exception {
  final int code;
  HttpExceptionWithCode(this.code);
}
