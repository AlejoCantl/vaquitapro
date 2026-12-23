import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../domain/errors/domain_exception.dart';
import '../controllers/vaquita_controller.dart';

class SyncSettingsScreen extends StatefulWidget {
  const SyncSettingsScreen({super.key, required this.controller});

  final VaquitaController controller;

  @override
  State<SyncSettingsScreen> createState() => _SyncSettingsScreenState();
}

class _SyncSettingsScreenState extends State<SyncSettingsScreen> {
  late final TextEditingController _urlCtrl;
  bool _busy = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.controller.neonApiUrl);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _runAction(Future<String> Function() action) async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    try {
      final msg = await action();
      if (mounted) setState(() => _statusMessage = msg);
    } on DomainException catch (e) {
      if (mounted) setState(() => _statusMessage = e.message);
    } catch (e) {
      if (mounted) setState(() => _statusMessage = 'Error de conexión: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Sincronización Neon')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Arquitectura Offline-First + Neon PostgreSQL',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tus datos se guardan primero en SQLite en tu teléfono (100 % gratis y sin internet). Cuando despliegues tu API de VaquitaPro conectada a Neon PostgreSQL, pega aquí su URL para sincronizar en la nube sin exponer credenciales en el APK.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _urlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'URL de la API Neon',
                      hintText: 'https://tu-vaquitapro-api.run.app',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _runAction(() async {
                                  final ok = await widget.controller
                                      .testNeonConnection(_urlCtrl.text);
                                  return ok
                                      ? 'Conexión exitosa con la API Neon (/health OK).'
                                      : 'No se pudo conectar con la URL indicada.';
                                }),
                        icon: const Icon(Icons.wifi_tethering),
                        label: const Text('Probar /health'),
                      ),
                      FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _runAction(() async {
                                  final count = await widget.controller
                                      .pushToNeon(_urlCtrl.text);
                                  return 'Subidos $count grupos a Neon PostgreSQL.';
                                }),
                        icon: const Icon(Icons.cloud_upload_outlined),
                        label: const Text('Subir a Neon'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _busy
                            ? null
                            : () => _runAction(() async {
                                  final count = await widget.controller
                                      .pullFromNeon(_urlCtrl.text);
                                  return 'Descargados $count grupos desde Neon.';
                                }),
                        icon: const Icon(Icons.cloud_download_outlined),
                        label: const Text('Descargar'),
                      ),
                    ],
                  ),
                  if (_busy) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(),
                  ],
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(_statusMessage!),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () async {
              final json = await widget.controller.exportBackupJson();
              await Clipboard.setData(ClipboardData(text: json));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Respaldo JSON copiado al portapapeles'),
                ),
              );
            },
            icon: const Icon(Icons.data_object),
            label: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Copiar respaldo JSON local'),
            ),
          ),
        ],
      ),
    );
  }
}
