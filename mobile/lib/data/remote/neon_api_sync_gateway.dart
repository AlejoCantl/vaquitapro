import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/entities/models.dart';
import '../../domain/errors/domain_exception.dart';
import '../../domain/repositories/contracts.dart';

String _normalizeBaseUrl(String raw) {
  final trimmed = raw.trim().replaceAll(RegExp(r'/+$'), '');
  if (trimmed.isEmpty) {
    throw const DomainException('Ingresa primero la URL de tu API Neon.');
  }
  if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
    return 'https://$trimmed';
  }
  return trimmed;
}

Map<String, String> _buildHeaders(SyncConfig config, {Map<String, String>? extra}) {
  final headers = <String, String>{
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    ...?extra,
  };
  final token = config.bearerToken.trim();
  if (token.isNotEmpty) {
    headers['Authorization'] =
        token.toLowerCase().startsWith('bearer ') ? token : 'Bearer $token';
  }
  return headers;
}

String _extractErrorHint(String body) {
  final trimmed = body.trim();
  if (trimmed.isEmpty) return '';
  try {
    final decoded = jsonDecode(trimmed);
    if (decoded is Map<String, dynamic>) {
      final msg = decoded['message'] ?? decoded['error'] ?? decoded['hint'];
      if (msg != null && msg.toString().isNotEmpty) {
        return msg.toString();
      }
    }
  } catch (_) {}
  return trimmed.length > 140 ? '${trimmed.substring(0, 140)}...' : trimmed;
}

/// Custom VaquitaPro Node/PostgreSQL REST API gateway (`/health`, `/api/groups`).
class NeonApiSyncGateway implements SyncGateway {
  NeonApiSyncGateway({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _uri(String baseUrl, String path) => Uri.parse('${_normalizeBaseUrl(baseUrl)}$path');

  @override
  Future<SyncCheckResult> checkHealth(SyncConfig config) async {
    try {
      final res = await _client
          .get(_uri(config.baseUrl, '/health'), headers: _buildHeaders(config))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return const SyncCheckResult(
          ok: true,
          message: 'Conexión exitosa con VaquitaPro API (/health OK).',
        );
      }
      final hint = _extractErrorHint(res.body);
      return SyncCheckResult(
        ok: false,
        message: 'La API respondió HTTP ${res.statusCode}${hint.isNotEmpty ? ': $hint' : ''}.',
      );
    } on DomainException catch (e) {
      return SyncCheckResult(ok: false, message: e.message);
    } catch (e) {
      return SyncCheckResult(ok: false, message: 'No se pudo conectar: $e');
    }
  }

  @override
  Future<void> pushGroupSnapshot(SyncConfig config, Group group) async {
    final res = await _client
        .put(
          _uri(config.baseUrl, '/api/groups/${Uri.encodeComponent(group.id)}/snapshot'),
          headers: _buildHeaders(config),
          body: jsonEncode(group.toJson()),
        )
        .timeout(const Duration(seconds: 12));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      final hint = _extractErrorHint(res.body);
      throw DomainException(
        'Error al subir grupo (HTTP ${res.statusCode})${hint.isNotEmpty ? ': $hint' : ''}',
      );
    }
  }

  @override
  Future<List<Group>> fetchGroups(SyncConfig config) async {
    final res = await _client
        .get(_uri(config.baseUrl, '/api/groups'), headers: _buildHeaders(config))
        .timeout(const Duration(seconds: 12));

    if (res.statusCode != 200) {
      final hint = _extractErrorHint(res.body);
      throw DomainException(
        'Error al descargar datos (HTTP ${res.statusCode})${hint.isNotEmpty ? ': $hint' : ''}',
      );
    }

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final rawGroups = decoded['groups'] as List<dynamic>? ?? const [];
    return rawGroups
        .map((g) => Group.fromJson(Map<String, dynamic>.from(g as Map)))
        .toList();
  }
}

/// Open/Closed & Liskov Substitution (O & L):
/// Direct Neon Data API (PostgREST `/rest/v1`) gateway backed by `public.vaquita_groups`.
class NeonDataApiSyncGateway implements SyncGateway {
  NeonDataApiSyncGateway({http.Client? client}) : _client = client ?? http.Client();

  static const tableName = 'vaquita_groups';

  static const setupSql = '''
CREATE TABLE IF NOT EXISTS public.vaquita_groups (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  currency TEXT NOT NULL,
  payload JSONB NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DO \$\$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
    GRANT USAGE ON SCHEMA public TO authenticated;
    GRANT SELECT, INSERT, UPDATE, DELETE ON public.vaquita_groups TO authenticated;
  END IF;
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anonymous') THEN
    GRANT USAGE ON SCHEMA public TO anonymous;
    GRANT SELECT, INSERT, UPDATE, DELETE ON public.vaquita_groups TO anonymous;
  END IF;
END \$\$;
''';

  final http.Client _client;

  Uri _tableUri(String baseUrl, [String query = '']) {
    final clean = _normalizeBaseUrl(baseUrl);
    return Uri.parse('$clean/$tableName${query.isNotEmpty ? '?$query' : ''}');
  }

  @override
  Future<SyncCheckResult> checkHealth(SyncConfig config) async {
    try {
      final res = await _client
          .get(
            _tableUri(config.baseUrl, 'select=id&limit=1'),
            headers: _buildHeaders(config),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        return const SyncCheckResult(
          ok: true,
          message: 'Conectado a Neon Data API (tabla vaquita_groups lista).',
        );
      }

      final hint = _extractErrorHint(res.body);
      if (res.statusCode == 401 || res.statusCode == 403) {
        return SyncCheckResult(
          ok: false,
          message:
              'Neon Data API respondió HTTP ${res.statusCode}. Agrega tu Token Bearer (JWT) o ejecuta el SQL de permisos.${hint.isNotEmpty ? ' ($hint)' : ''}',
        );
      }
      if (res.statusCode == 404 || res.body.contains('PGRST205')) {
        return const SyncCheckResult(
          ok: false,
          message:
              'Neon respondió, pero falta crear la tabla vaquita_groups. Toca «Copiar SQL para Neon» y ejecútalo en el SQL Editor de Neon.',
        );
      }
      return SyncCheckResult(
        ok: false,
        message: 'Neon Data API respondió HTTP ${res.statusCode}${hint.isNotEmpty ? ': $hint' : ''}',
      );
    } on DomainException catch (e) {
      return SyncCheckResult(ok: false, message: e.message);
    } catch (e) {
      return SyncCheckResult(ok: false, message: 'No se pudo conectar con Neon: $e');
    }
  }

  @override
  Future<void> pushGroupSnapshot(SyncConfig config, Group group) async {
    final res = await _client
        .post(
          _tableUri(config.baseUrl, 'on_conflict=id'),
          headers: _buildHeaders(
            config,
            extra: const {'Prefer': 'resolution=merge-duplicates,return=minimal'},
          ),
          body: jsonEncode({
            'id': group.id,
            'name': group.name,
            'currency': group.currency.code,
            'payload': group.toJson(),
            'created_at': group.createdAt.toUtc().toIso8601String(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          }),
        )
        .timeout(const Duration(seconds: 12));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      final hint = _extractErrorHint(res.body);
      throw DomainException(
        'Error al subir a Neon Data API (HTTP ${res.statusCode})${hint.isNotEmpty ? ': $hint' : ''}',
      );
    }
  }

  @override
  Future<List<Group>> fetchGroups(SyncConfig config) async {
    final res = await _client
        .get(
          _tableUri(config.baseUrl, 'select=id,payload&order=updated_at.desc'),
          headers: _buildHeaders(config),
        )
        .timeout(const Duration(seconds: 12));

    if (res.statusCode != 200) {
      final hint = _extractErrorHint(res.body);
      throw DomainException(
        'Error al descargar desde Neon Data API (HTTP ${res.statusCode})${hint.isNotEmpty ? ': $hint' : ''}',
      );
    }

    final decoded = jsonDecode(res.body);
    if (decoded is! List) {
      throw const DomainException('Respuesta inesperada de Neon Data API.');
    }

    final groups = <Group>[];
    for (final row in decoded) {
      if (row is Map && row['payload'] is Map) {
        groups.add(Group.fromJson(Map<String, dynamic>.from(row['payload'] as Map)));
      }
    }
    return groups;
  }
}

/// Automatically routes between Neon Data API (`/rest/v1`) and custom VaquitaPro API.
class SmartSyncGateway implements SyncGateway {
  SmartSyncGateway({http.Client? client})
      : _customApi = NeonApiSyncGateway(client: client),
        _neonDataApi = NeonDataApiSyncGateway(client: client);

  final NeonApiSyncGateway _customApi;
  final NeonDataApiSyncGateway _neonDataApi;

  static bool isNeonDataApiUrl(String rawUrl) {
    final lower = rawUrl.trim().toLowerCase();
    return lower.contains('/rest/v1') || lower.contains('.apirest.');
  }

  SyncGateway _resolve(SyncConfig config) =>
      isNeonDataApiUrl(config.baseUrl) ? _neonDataApi : _customApi;

  @override
  Future<SyncCheckResult> checkHealth(SyncConfig config) =>
      _resolve(config).checkHealth(config);

  @override
  Future<void> pushGroupSnapshot(SyncConfig config, Group group) =>
      _resolve(config).pushGroupSnapshot(config, group);

  @override
  Future<List<Group>> fetchGroups(SyncConfig config) =>
      _resolve(config).fetchGroups(config);
}
