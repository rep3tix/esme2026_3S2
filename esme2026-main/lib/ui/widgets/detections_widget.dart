import 'package:esme26/data/models/detection.dart';
import 'package:esme26/ui/widgets/detection_common.dart';
import 'package:flutter/material.dart';

enum _Filter {
  toutes('Toutes'),
  aTraiter('À traiter'),
  menaces('Menaces'),
  amis('Amis'),
  fausses('Fausses alertes');

  final String label;
  const _Filter(this.label);

  bool matches(Detection d) => switch (this) {
        _Filter.toutes => true,
        _Filter.aTraiter => d.status == DetectionStatus.nouvelle,
        _Filter.menaces => d.status == DetectionStatus.menace,
        _Filter.amis => d.status == DetectionStatus.ami,
        _Filter.fausses => d.status == DetectionStatus.fausseAlerte,
      };
}

class DetectionsWidget extends StatefulWidget {
  final List<Detection> detections;
  final Function(Detection) onOpenDetection;

  const DetectionsWidget({
    super.key,
    required this.detections,
    required this.onOpenDetection,
  });

  @override
  State<DetectionsWidget> createState() => _DetectionsWidgetState();
}

class _DetectionsWidgetState extends State<DetectionsWidget> {
  _Filter _filter = _Filter.toutes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = widget.detections.where(_filter.matches).toList();

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              for (final f in _Filter.values) ...[
                ChoiceChip(
                  label: Text(
                      '${f.label} (${widget.detections.where(f.matches).length})'),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.inbox_outlined,
                          size: 48, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(height: 8),
                      Text('Aucune détection',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          )),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) => DetectionTile(
                    detection: shown[index],
                    onTap: () => widget.onOpenDetection(shown[index]),
                  ),
                ),
        ),
      ],
    );
  }
}
