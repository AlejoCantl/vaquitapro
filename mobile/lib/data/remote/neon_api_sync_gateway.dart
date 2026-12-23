import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../domain/entities/models.dart';
import '../../domain/errors/domain_exception.dart';
import '../../domain/repositories/contracts.dart';

/// HTTP client gateway communicating with the VaquitaPro Neon PostgreSQL REST API.
class NeonApiSyncGateway implements SyncGateway {
  NeonApiSyncGateway({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _uri(String baseUrl, String path) {
    final normalized = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (normalized.isEmpty) {
      throw const DomainException('Configura primero la URL de tu API Neon.');
    }
    return Uri.parse('$normalized$path');
  }

  @override
  Future<bool> checkHealth(String baseUrl) async {
    try {
      final res = await _client
          .get(_uri(baseUrl, '/health'))
          .timeout(const Duration(seconds: 8));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> pushGroupSnapshot(String baseUrl, Group group) async {
    final res = await _client
        .put(
          _uri(baseUrl, '/api/groups/${Uri.encodeComponent(group.id)}/snapshot'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(group.toJson()),
        )
        .timeout(const Duration(seconds: 12));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DomainException('Error al subir grupo a Neon API (${res.statusCode}).');
    }
  }

  @override
  Future<List<Group>> fetchGroups(String baseUrl) async {
    final res = await _client
        .get(_uri(baseUrl, '/api/groups'))
        .timeout(const Duration(seconds: 12));

    if (res.statusCode != 200) {
      throw DomainException('Error al descargar datos desde Neon API (${res.statusCode}).');
    }

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final rawGroups = decoded['groups'] as List<dynamic>? ?? const [];
    return rawGroups
        .map((g) => Group.fromJson(Map<String, dynamic>.from(g as Map)))
        .toList();
  }
}
