import 'dart:async';

import 'package:esme26/data/models/detection.dart';
import 'package:esme26/data/models/user.dart';
import 'package:esme26/data/repositories/camera_settings_repository.dart';
import 'package:esme26/data/services/drone_simulator.dart';
import 'package:esme26/ui/widgets/camera_widget.dart';
import 'package:esme26/ui/widgets/dashboard_widget.dart';
import 'package:esme26/ui/widgets/detection_common.dart';
import 'package:esme26/ui/widgets/detections_widget.dart';
import 'package:esme26/ui/widgets/radar_widget.dart';
import 'package:esme26/ui/widgets/sensors_widget.dart';
import 'package:flutter/material.dart';

/// Interface de l'opérateur après la connexion.
class OperatorHomeWidget extends StatefulWidget {
  final User user;
  final VoidCallback onLogout;

  /// Source des détections. Si null, un simulateur est créé.
  final DroneSimulator? simulator;

  /// Où enregistrer l'adresse de la Raspberry Pi. Si null, elle n'est
  /// gardée que pendant la session.
  final CameraSettingsRepository? cameraSettings;

  const OperatorHomeWidget({
    super.key,
    required this.user,
    required this.onLogout,
    this.simulator,
    this.cameraSettings,
  });

  @override
  State<OperatorHomeWidget> createState() => _OperatorHomeWidgetState();
}

class _OperatorHomeWidgetState extends State<OperatorHomeWidget> {
  static const _titles = [
    'Tableau de bord',
    'Radar',
    'Caméra',
    'Détections',
    'Capteurs',
  ];
  static const _detectionsTab = 3;

  late final DroneSimulator _simulator = widget.simulator ?? DroneSimulator();
  late final StreamSubscription<Detection> _subscription;
  int _tab = 0;
  String? _cameraAddress;

  @override
  void initState() {
    super.initState();
    _cameraAddress = widget.cameraSettings?.address;
    _subscription = _simulator.newDetections.listen(_onNewDetection);
    _simulator.start();
  }

  Future<void> _setCameraAddress(String address) async {
    setState(() => _cameraAddress = address);
    await widget.cameraSettings?.setAddress(address);
  }

  @override
  void dispose() {
    _subscription.cancel();
    _simulator.stop();
    if (widget.simulator == null) _simulator.dispose();
    super.dispose();
  }

  void _onNewDetection(Detection d) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text('Nouveau drone détecté : ${d.droneType} '
          'à ${formatDistance(d.distance)} (${cardinal(d.bearing)})'),
      action: SnackBarAction(label: 'Voir', onPressed: () => _openDetection(d)),
    ));
  }

  void _openDetection(Detection d) {
    showDetectionDetails(
      context,
      detection: d,
      listenable: _simulator,
      onAcknowledge: (status) => _simulator.acknowledge(
        d,
        status,
        '${widget.user.firstName} ${widget.user.lastName}'.trim(),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text('La surveillance continuera sans vous.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.onLogout();
  }

  Widget _body() {
    final sim = _simulator;
    return switch (_tab) {
      0 => DashboardWidget(
          user: widget.user,
          threatLevel: sim.threatLevel,
          detections: sim.detections,
          activeCount: sim.activeDetections.length,
          pendingCount: sim.pendingCount,
          onlineSensors: sim.onlineSensorCount,
          totalSensors: sim.sensors.length,
          onOpenDetection: _openDetection,
          onShowAllDetections: () => setState(() => _tab = _detectionsTab),
        ),
      1 => RadarWidget(
          detections: sim.activeDetections,
          onOpenDetection: _openDetection,
        ),
      2 => CameraWidget(
          address: _cameraAddress,
          onAddressChanged: _setCameraAddress,
        ),
      3 => DetectionsWidget(
          detections: sim.detections,
          onOpenDetection: _openDetection,
        ),
      _ => SensorsWidget(sensors: sim.sensors),
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _simulator,
      builder: (context, _) {
        final level = _simulator.threatLevel;
        final pending = _simulator.pendingCount;

        return Scaffold(
          appBar: AppBar(
            title: Text(_titles[_tab]),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Tooltip(
                  message: 'Données simulées : le système réel '
                      "n'est pas encore connecté",
                  child: Chip(
                    avatar: const Icon(Icons.science_outlined, size: 16),
                    label: const Text('Simulation'),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
              Tooltip(
                message: 'Niveau de menace : ${level.label}',
                child: Icon(Icons.circle, size: 14, color: threatColor(level)),
              ),
              IconButton(
                tooltip: 'Se déconnecter',
                icon: const Icon(Icons.logout),
                onPressed: _confirmLogout,
              ),
            ],
          ),
          body: _body(),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (index) => setState(() => _tab = index),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: 'Accueil',
              ),
              const NavigationDestination(
                icon: Icon(Icons.radar),
                label: 'Radar',
              ),
              const NavigationDestination(
                icon: Icon(Icons.videocam_outlined),
                selectedIcon: Icon(Icons.videocam),
                label: 'Caméra',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  child: const Icon(Icons.notifications_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  child: const Icon(Icons.notifications),
                ),
                label: 'Détections',
              ),
              const NavigationDestination(
                icon: Icon(Icons.sensors_outlined),
                selectedIcon: Icon(Icons.sensors),
                label: 'Capteurs',
              ),
            ],
          ),
        );
      },
    );
  }
}
