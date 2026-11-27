import 'package:esme26/data/models/sensor.dart';
import 'package:esme26/ui/widgets/detection_common.dart';
import 'package:flutter/material.dart';

class SensorsWidget extends StatelessWidget {
  final List<Sensor> sensors;

  const SensorsWidget({super.key, required this.sensors});

  IconData _icon(SensorType type) => switch (type) {
        SensorType.radar => Icons.radar,
        SensorType.radioFrequence => Icons.settings_input_antenna,
        SensorType.camera => Icons.videocam_outlined,
        SensorType.acoustique => Icons.mic_none,
      };

  Color _batteryColor(double level) {
    if (level < 0.2) return dangerColor;
    if (level < 0.5) return warningColor;
    return safeColor;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final s in sensors)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(child: Icon(_icon(s.type))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.name, style: theme.textTheme.titleMedium),
                            Text('${s.type.label} · ${s.id}',
                                style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                      Chip(
                        avatar: Icon(Icons.circle,
                            size: 10,
                            color: s.online ? safeColor : dangerColor),
                        label: Text(s.online ? 'En ligne' : 'Hors ligne'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.battery_std, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: s.battery,
                          color: _batteryColor(s.battery),
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('${(s.battery * 100).round()} %'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Dernier signal : ${formatAgo(s.lastSeen)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: s.online ? null : dangerColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
