import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/remote/neon_api_sync_gateway.dart';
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
  late final TextEditingController _tokenCtrl;
  bool _busy = false;
  bool _obscureToken = true;
  bool? _lastOk;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.controller.neonApiUrl);
    _tokenCtrl = TextEditingController(text: widget.controller.neonBearerToken);
    _urlCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  bool get _isNeonDataApi => SmartSyncGateway.isNeonDataApiUrl(_urlCtrl.text);

  Future<void> _runAction(Future<(bool, String)> Function() action) async {
    setState(() {
      _busy = true;
      _statusMessage = null;
      _lastOk = null;
    });
    try {
      final (ok, msg) = await action();
      if (mounted) {
        setState(() {
          _lastOk = ok;
          _statusMessage = msg;
        });
      }
    } on DomainException catch (e) {
      if (mounted) {
        setState(() {
          _lastOk = false;
          _statusMessage = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _lastOk = false;
          _statusMessage = 'Error de conexión: $e';
        });
      }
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
                    'SQLite Offline-First + Neon PostgreSQL',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Compatible automáticamente con Neon Data API (/rest/v1) directo o con tu backend Node propio de VaquitaPro.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Chip(
                    avatar: Icon(
                      _isNeonDataApi ? Icons.bolt_outlined : Icons.dns_outlined,
                      size: 18,
                    ),
                    label: Text(
                      _isNeonDataApi
                          ? 'Detectado: Neon Data API (/rest/v1)'
                          : 'Modo: API REST VaquitaPro',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _urlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'URL de Neon Data API o Backend',
                      hintText: 'https://ep-xxx.apirest.us-east-1.aws.neon.tech/neondb/rest/v1',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _tokenCtrl,
                    obscureText: _obscureToken,
                    decoration: InputDecoration(
                      labelText: 'Token Bearer / JWT (déjalo vacío para JWT automático)',
                      hintText: 'Opcional: se obtiene solo desde Neon Auth',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: _obscureToken ? 'Mostrar token' : 'Ocultar token',
                        icon: Icon(
                          _obscureToken
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() => _obscureToken = !_obscureToken),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _runAction(() async {
                                  final result = await widget.controller
                                      .testNeonConnection(
                                    url: _urlCtrl.text,
                                    bearerToken: _tokenCtrl.text,
                                  );
                                  return (result.ok, result.message);
                                }),
                        icon: const Icon(Icons.wifi_tethering),
                        label: const Text('Probar conexión'),
                      ),
                      FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _runAction(() async {
                                  final count = await widget.controller
                                      .pushToNeon(
                                    url: _urlCtrl.text,
                                    bearerToken: _tokenCtrl.text,
                                  );
                                  return (
                                    true,
                                    'Subidos $count grupos a Neon PostgreSQL.',
                                  );
                                }),
                        icon: const Icon(Icons.cloud_upload_outlined),
                        label: const Text('Subir a Neon'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _busy
                            ? null
                            : () => _runAction(() async {
                                  final count = await widget.controller
                                      .pullFromNeon(
                                    url: _urlCtrl.text,
                                    bearerToken: _tokenCtrl.text,
                                  );
                                  return (
                                    true,
                                    'Descargados $count grupos desde Neon.',
                                  );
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
                        color: _lastOk == true
                            ? theme.colorScheme.primaryContainer
                            : _lastOk == false
                                ? theme.colorScheme.errorContainer
                                : theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _statusMessage!,
                        style: TextStyle(
                          color: _lastOk == true
                              ? theme.colorScheme.onPrimaryContainer
                              : _lastOk == false
                                  ? theme.colorScheme.onErrorContainer
                                  : theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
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
                    'Paso único para Neon Data API (/rest/v1)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Copia este SQL y ejecútalo una sola vez en el SQL Editor de tu proyecto Neon para crear la tabla vaquita_groups y sus permisos:',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          const ClipboardData(
                            text: NeonDataApiSyncGateway.setupSql,
                          ),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('SQL copiado. Pégalo en Neon SQL Editor'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.code),
                      label: const Text('Copiar SQL para Neon'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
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
