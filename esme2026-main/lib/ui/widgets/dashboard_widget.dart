import 'package:esme26/data/models/detection.dart';
import 'package:esme26/data/models/user.dart';
import 'package:esme26/data/services/drone_simulator.dart';
import 'package:esme26/ui/widgets/detection_common.dart';
import 'package:flutter/material.dart';

class DashboardWidget extends StatelessWidget {
  final User user;
  final ThreatLevel threatLevel;
  final List<Detection> detections;
  final int activeCount;
  final int pendingCount;
  final int onlineSensors;
  final int totalSensors;
  final Function(Detection) onOpenDetection;
  final VoidCallback onShowAllDetections;

  const DashboardWidget({
    super.key,
    required this.user,
    required this.threatLevel,
    required this.detections,
    required this.activeCount,
    required this.pendingCount,
    required this.onlineSensors,
    required this.totalSensors,
    required this.onOpenDetection,
    required this.onShowAllDetections,
  });

  Widget _stat(BuildContext context, String label, String value, IconData icon,
      {Color? color}) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color ?? theme.colorScheme.primary),
              const SizedBox(height: 8),
              Text(value, style: theme.textTheme.headlineSmall),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  )),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = threatColor(threatLevel);
    final recent = detections.take(5).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Bonjour ${user.firstName}', style: theme.textTheme.headlineSmall),
        Text(
          'Surveillance du site en cours',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),

        // ----- Niveau de menace -----
        Card(
          color: color.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: color, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Icon(threatIcon(threatLevel), size: 48, color: color),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Niveau de menace',
                          style: theme.textTheme.labelLarge),
                      Text(
                        threatLevel.label.toUpperCase(),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                        ),
                      ),
                      Text(threatLevel.description),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // ----- Statistiques -----
        Row(
          children: [
            _stat(context, 'Drones actifs', '$activeCount', Icons.flight),
            const SizedBox(width: 4),
            _stat(context, 'À traiter', '$pendingCount',
                Icons.notification_important_outlined,
                color: pendingCount > 0 ? warningColor : null),
            const SizedBox(width: 4),
            _stat(context, 'Capteurs', '$onlineSensors/$totalSensors',
                Icons.sensors,
                color: onlineSensors < totalSensors ? warningColor : null),
          ],
        ),
        const SizedBox(height: 16),

        // ----- Dernières détections -----
        Row(
          children: [
            Expanded(
              child: Text('Dernières détections',
                  style: theme.textTheme.titleMedium),
            ),
            TextButton(
              onPressed: onShowAllDetections,
              child: const Text('Tout voir'),
            ),
          ],
        ),
        if (recent.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.radar),
              title: Text('Aucune détection pour le moment'),
              subtitle: Text('Les capteurs surveillent la zone'),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final d in recent) ...[
                  DetectionTile(
                      detection: d, onTap: () => onOpenDetection(d)),
                  if (d != recent.last) const Divider(height: 1),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
