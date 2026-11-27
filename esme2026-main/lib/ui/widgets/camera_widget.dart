import 'package:esme26/data/models/camera_detection.dart';
import 'package:esme26/data/services/pi_camera_client.dart';
import 'package:esme26/ui/widgets/detection_common.dart';
import 'package:flutter/material.dart';

/// Vidéo de la Camera Module 3 (Raspberry Pi 5) avec les détections de l'IA.
class CameraWidget extends StatefulWidget {
  /// Adresse de la Pi, ex. "http://192.168.1.42:8000". Null si pas configurée.
  final String? address;
  final Function(String address) onAddressChanged;

  /// Permet d'injecter un client (tests). Sinon il est créé à partir de [address].
  final PiCameraClient Function(Uri baseUrl)? clientBuilder;

  const CameraWidget({
    super.key,
    required this.address,
    required this.onAddressChanged,
    this.clientBuilder,
  });

  @override
  State<CameraWidget> createState() => _CameraWidgetState();
}

class _CameraWidgetState extends State<CameraWidget> {
  PiCameraClient? _client;
  TextEditingController addressController = TextEditingController();

  @override
  void initState() {
    super.initState();
    addressController.text = _shortAddress(widget.address);
    _connect();
  }

  @override
  void didUpdateWidget(CameraWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.address != widget.address) {
      _disconnect();
      _connect();
    }
  }

  @override
  void dispose() {
    _disconnect();
    addressController.dispose();
    super.dispose();
  }

  void _connect() {
    final uri =
        widget.address == null ? null : PiCameraClient.parseAddress(widget.address!);
    if (uri == null) return;
    _client = (widget.clientBuilder ?? (u) => PiCameraClient(baseUrl: u))(uri)
      ..start();
  }

  void _disconnect() {
    _client?.dispose();
    _client = null;
  }

  String _shortAddress(String? address) =>
      (address ?? '').replaceFirst(RegExp(r'^https?://'), '');

  void _submitAddress() {
    final uri = PiCameraClient.parseAddress(addressController.text);
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Adresse invalide. Exemple : 192.168.1.42:8000')));
      return;
    }
    FocusScope.of(context).unfocus();
    widget.onAddressChanged(uri.toString());
  }

  Future<void> _editAddress() async {
    addressController.text = _shortAddress(widget.address);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Adresse de la Raspberry Pi'),
        content: _addressField(onSubmitted: () => Navigator.of(dialogContext).pop(true)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (confirmed == true) _submitAddress();
  }

  Widget _addressField({required VoidCallback onSubmitted}) {
    return TextField(
      controller: addressController,
      decoration: const InputDecoration(
        labelText: 'Adresse IP et port',
        hintText: '192.168.1.42:8000',
        prefixIcon: Icon(Icons.router_outlined),
        border: OutlineInputBorder(),
        filled: true,
      ),
      keyboardType: TextInputType.url,
      autocorrect: false,
      onSubmitted: (_) => onSubmitted(),
    );
  }

  // ---------- Écran de configuration ----------

  Widget _setup(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Icon(Icons.videocam_off_outlined,
            size: 64, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(height: 12),
        Text('Caméra non configurée',
            textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          'Lancez camera_server.py sur la Raspberry Pi 5, puis entrez son '
          'adresse. Le téléphone et la Pi doivent être sur le même réseau Wi-Fi.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        _addressField(onSubmitted: _submitAddress),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _submitAddress,
          icon: const Icon(Icons.link),
          label: const Text('Se connecter à la caméra'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: const Icon(Icons.terminal),
            title: const Text("Trouver l'adresse de la Pi"),
            subtitle: const Text(
                'Sur la Pi, tapez « hostname -I ». Le serveur écoute sur le port 8000.'),
          ),
        ),
      ],
    );
  }

  // ---------- Vidéo ----------

  Widget _video(ThemeData theme, PiCameraClient client) {
    final size = client.frameSize;
    final aspect = size == null ? 16 / 9 : size.width / size.height;
    final connected = client.state == CameraConnection.connected;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: aspect,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Colors.black),
            if (client.image != null)
              Image.memory(
                client.image!,
                gaplessPlayback: true,
                fit: BoxFit.fill,
                errorBuilder: (_, _, _) => const SizedBox(),
              ),
            CustomPaint(painter: _BoxesPainter(client.detections)),

            // Badge en direct / hors ligne
            Positioned(
              top: 8,
              left: 8,
              child: _badge(
                connected ? 'EN DIRECT' : 'HORS LIGNE',
                connected ? dangerColor : Colors.grey.shade700,
                icon: Icons.circle,
              ),
            ),
            if (connected && client.fps != null)
              Positioned(
                top: 8,
                right: 8,
                child: _badge('${client.fps!.toStringAsFixed(0)} img/s',
                    Colors.black54),
              ),

            if (client.state == CameraConnection.connecting &&
                client.image == null)
              const Center(child: CircularProgressIndicator()),

            if (client.state == CameraConnection.error)
              ColoredBox(
                color: Colors.black.withValues(alpha: 0.6),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.wifi_off, color: Colors.white, size: 40),
                      const SizedBox(height: 8),
                      Text(client.errorMessage ?? 'Connexion perdue',
                          style: const TextStyle(color: Colors.white)),
                      const SizedBox(height: 4),
                      const Text('Nouvelle tentative en cours…',
                          style: TextStyle(color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 8, color: Colors.white),
            const SizedBox(width: 4),
          ],
          Text(text,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1)),
        ],
      ),
    );
  }

  Widget _live(ThemeData theme, PiCameraClient client) {
    final drones = client.detections;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _video(theme, client),
        const SizedBox(height: 12),

        if (drones.isNotEmpty)
          Card(
            color: dangerColor.withValues(alpha: 0.12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: dangerColor),
            ),
            child: ListTile(
              leading: const Icon(Icons.gpp_maybe_outlined, color: dangerColor),
              title: Text(
                '${drones.length} objet(s) détecté(s) par la caméra',
                style: const TextStyle(
                    color: dangerColor, fontWeight: FontWeight.bold),
              ),
            ),
          ),

        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text('Dans le champ de la caméra',
                    style: theme.textTheme.titleMedium),
              ),
              if (drones.isEmpty)
                const ListTile(
                  leading: Icon(Icons.check_circle_outline, color: safeColor),
                  title: Text('Aucun drone détecté'),
                )
              else
                for (final d in drones)
                  ListTile(
                    leading: const Icon(Icons.crop_free, color: dangerColor),
                    title: Text(d.label),
                    subtitle: LinearProgressIndicator(
                      value: d.confidence,
                      color: dangerColor,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    trailing: Text('${(d.confidence * 100).round()} %'),
                  ),
            ],
          ),
        ),

        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.memory),
                title: const Text('Raspberry Pi 5 · Camera Module 3'),
                subtitle: Text(_shortAddress(widget.address)),
                trailing: IconButton(
                  tooltip: "Changer l'adresse",
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: _editAddress,
                ),
              ),
              if (client.model != null)
                ListTile(
                  leading: const Icon(Icons.psychology_outlined),
                  title: const Text("Modèle d'IA"),
                  subtitle: Text(client.model!),
                ),
              if (client.lastUpdate != null)
                ListTile(
                  leading: const Icon(Icons.schedule),
                  title: const Text('Dernière image'),
                  subtitle: Text(formatTime(client.lastUpdate!)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final client = _client;
    if (client == null) return _setup(theme);
    return ListenableBuilder(
      listenable: client,
      builder: (context, _) => _live(theme, client),
    );
  }
}

/// Dessine les cadres des détections par-dessus l'image.
class _BoxesPainter extends CustomPainter {
  final List<CameraDetection> detections;
  _BoxesPainter(this.detections);

  @override
  void paint(Canvas canvas, Size size) {
    for (final d in detections) {
      final rect = Rect.fromLTWH(
        d.box.left * size.width,
        d.box.top * size.height,
        d.box.width * size.width,
        d.box.height * size.height,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = dangerColor,
      );

      final label = TextPainter(
        text: TextSpan(
          text: ' ${d.label} ${(d.confidence * 100).round()} % ',
          style: const TextStyle(
              color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final top = rect.top - label.height < 0 ? rect.bottom : rect.top - label.height;
      canvas.drawRect(
        Rect.fromLTWH(rect.left, top, label.width, label.height),
        Paint()..color = dangerColor,
      );
      label.paint(canvas, Offset(rect.left, top));
    }
  }

  @override
  bool shouldRepaint(_BoxesPainter old) => old.detections != detections;
}
