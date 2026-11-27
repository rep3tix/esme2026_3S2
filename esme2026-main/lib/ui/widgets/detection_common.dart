import 'package:esme26/data/models/detection.dart';
import 'package:esme26/data/services/drone_simulator.dart';
import 'package:flutter/material.dart';

// ---------- Couleurs et icônes ----------

const Color safeColor = Color(0xFF2E9E5B);
const Color warningColor = Color(0xFFF08C00);
const Color dangerColor = Color(0xFFE03131);
const Color friendlyColor = Color(0xFF1C7ED6);

Color threatColor(ThreatLevel level) => switch (level) {
      ThreatLevel.normal => safeColor,
      ThreatLevel.vigilance => warningColor,
      ThreatLevel.alerte => dangerColor,
    };

IconData threatIcon(ThreatLevel level) => switch (level) {
      ThreatLevel.normal => Icons.verified_user_outlined,
      ThreatLevel.vigilance => Icons.warning_amber_rounded,
      ThreatLevel.alerte => Icons.gpp_maybe_outlined,
    };

Color statusColor(Detection d) {
  if (!d.inRange && d.status == DetectionStatus.nouvelle) return Colors.grey;
  return switch (d.status) {
    DetectionStatus.nouvelle => warningColor,
    DetectionStatus.menace => dangerColor,
    DetectionStatus.ami => friendlyColor,
    DetectionStatus.fausseAlerte => Colors.grey,
  };
}

IconData statusIcon(DetectionStatus status) => switch (status) {
      DetectionStatus.nouvelle => Icons.help_outline,
      DetectionStatus.menace => Icons.gpp_bad_outlined,
      DetectionStatus.ami => Icons.handshake_outlined,
      DetectionStatus.fausseAlerte => Icons.do_not_disturb_on_outlined,
    };

// ---------- Formats ----------

String formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
}

String formatTime(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}

String cardinal(double bearing) {
  const points = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
  return points[((bearing + 22.5) % 360 ~/ 45)];
}

String formatAgo(DateTime t) {
  final seconds = DateTime.now().difference(t).inSeconds;
  if (seconds < 5) return "à l'instant";
  if (seconds < 60) return 'il y a $seconds s';
  final minutes = seconds ~/ 60;
  if (minutes < 60) return 'il y a $minutes min';
  return 'il y a ${minutes ~/ 60} h';
}

// ---------- Ligne de détection ----------

class DetectionTile extends StatelessWidget {
  final Detection detection;
  final VoidCallback onTap;

  const DetectionTile({super.key, required this.detection, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final d = detection;
    final color = statusColor(d);
    final where = d.inRange
        ? '${formatDistance(d.distance)} · ${cardinal(d.bearing)}'
        : 'Hors de portée';

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.15),
        foregroundColor: color,
        child: const Icon(Icons.flight),
      ),
      title: Text('#${d.id} · ${d.droneType}'),
      subtitle: Text('$where · ${formatTime(d.detectedAt)}'),
      trailing: Chip(
        label: Text(d.status.label),
        labelStyle: TextStyle(color: color, fontSize: 12),
        side: BorderSide(color: color),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

// ---------- Fiche de détail ----------

/// Ouvre la fiche d'une détection. [listenable] permet de mettre à jour
/// la position en direct pendant que la fiche est ouverte.
void showDetectionDetails(
  BuildContext context, {
  required Detection detection,
  required Listenable listenable,
  required void Function(DetectionStatus status) onAcknowledge,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final d = detection;
        final theme = Theme.of(context);
        final color = statusColor(d);

        Widget info(IconData icon, String label, String value) => ListTile(
              dense: true,
              leading: Icon(icon),
              title: Text(label),
              trailing: Text(value, style: theme.textTheme.titleSmall),
            );

        void choose(DetectionStatus status) {
          onAcknowledge(status);
          Navigator.of(sheetContext).pop();
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: color.withValues(alpha: 0.15),
                      foregroundColor: color,
                      child: const Icon(Icons.flight),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Détection #${d.id}',
                              style: theme.textTheme.titleLarge),
                          Text(d.droneType,
                              style: theme.textTheme.bodyMedium),
                        ],
                      ),
                    ),
                    Chip(
                      avatar: Icon(statusIcon(d.status), color: color, size: 18),
                      label: Text(d.status.label),
                      labelStyle: TextStyle(color: color),
                      side: BorderSide(color: color),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (!d.inRange)
                  Card(
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: const ListTile(
                      leading: Icon(Icons.signal_wifi_off),
                      title: Text('Le drone est sorti de la portée des capteurs'),
                    ),
                  ),
                info(Icons.social_distance, 'Distance',
                    d.inRange ? formatDistance(d.distance) : '—'),
                info(Icons.explore_outlined, 'Direction',
                    '${d.bearing.round()}° (${cardinal(d.bearing)})'),
                info(Icons.height, 'Altitude', '${d.altitude.round()} m'),
                info(Icons.speed, 'Vitesse',
                    '${(d.speed * 3.6).round()} km/h'),
                info(Icons.insights, 'Confiance',
                    '${(d.confidence * 100).round()} %'),
                info(Icons.sensors, 'Capteur', d.sensorName),
                info(Icons.schedule, 'Détecté à', formatTime(d.detectedAt)),
                if (d.acknowledgedBy != null)
                  info(Icons.person_outline, 'Traité par',
                      '${d.acknowledgedBy} à ${formatTime(d.acknowledgedAt!)}'),
                const SizedBox(height: 16),
                Text('Classer cette détection',
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: dangerColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => choose(DetectionStatus.menace),
                  icon: Icon(statusIcon(DetectionStatus.menace)),
                  label: const Text('Menace confirmée'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () => choose(DetectionStatus.ami),
                        icon: Icon(statusIcon(DetectionStatus.ami)),
                        label: const Text('Drone ami'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () => choose(DetectionStatus.fausseAlerte),
                        icon: Icon(statusIcon(DetectionStatus.fausseAlerte)),
                        label: const Text('Fausse alerte'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
