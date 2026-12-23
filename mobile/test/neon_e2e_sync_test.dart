import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vaquitapro/core/di/service_locator.dart';
import 'package:vaquitapro/data/remote/neon_api_sync_gateway.dart';
import 'package:vaquitapro/domain/entities/models.dart';
import 'package:vaquitapro/domain/repositories/contracts.dart';

void main() {
  test('SmartSyncGateway detects Neon Data API /rest/v1 URLs accurately', () {
    expect(
      SmartSyncGateway.isNeonDataApiUrl(
        'https://ep-cool.apirest.us-east-1.aws.neon.tech/neondb/rest/v1',
      ),
      isTrue,
    );
    expect(
      SmartSyncGateway.isNeonDataApiUrl(
        'ep-cool.apirest.us-east-1.aws.neon.tech/neondb/rest/v1',
      ),
      isTrue,
    );
    expect(
      SmartSyncGateway.isNeonDataApiUrl('https://vaquitapro-api.onrender.com'),
      isFalse,
    );
  });

  test('NeonDataApiSyncGateway pushes and fetches snapshots via PostgREST /rest/v1',
      () async {
    final storedRows = <Map<String, dynamic>>[];

    final mockClient = MockClient((req) async {
      expect(req.headers['Authorization'], 'Bearer test-jwt-123');
      if (req.method == 'GET' && req.url.path.endsWith('/vaquita_groups')) {
        return http.Response(jsonEncode(storedRows), 200);
      }
      if (req.method == 'POST' && req.url.path.endsWith('/vaquita_groups')) {
        expect(req.url.queryParameters['on_conflict'], 'id');
        expect(req.headers['Prefer'], contains('resolution=merge-duplicates'));
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        storedRows.removeWhere((r) => r['id'] == body['id']);
        storedRows.add({'id': body['id'], 'payload': body['payload']});
        return http.Response('', 201);
      }
      return http.Response('Not found', 404);
    });

    final gateway = SmartSyncGateway(client: mockClient);
    const config = SyncConfig(
      baseUrl: 'ep-demo.apirest.us-east-1.aws.neon.tech/neondb/rest/v1',
      bearerToken: 'test-jwt-123',
    );

    final check = await gateway.checkHealth(config);
    expect(check.ok, isTrue);

    final clientA = AppDependencies.inMemory(syncGateway: gateway);
    final group = await clientA.createGroup(
      name: 'Medellín',
      currency: CurrencyCode.cop,
      memberNames: const ['Ana', 'Luis'],
    );
    await clientA.addExpense(
      groupId: group.id,
      description: 'Café',
      amountMinor: 24000,
      paidByMemberId: group.members.first.id,
      splitType: SplitType.equal,
      participantIds: group.members.map((m) => m.id).toList(),
    );

    expect(await clientA.syncWithNeon.pushAll(config), 1);

    final clientB = AppDependencies.inMemory(syncGateway: gateway);
    expect(await clientB.syncWithNeon.pullAll(config), 1);
    final summaryB = await clientB.computeGroupSummary(group.id);
    expect(summaryB.totalSpentMinor, 24000);
    expect(summaryB.transfers.single.amountMinor, 12000);
  });

  test('E2E HTTP sync: Flutter SmartSyncGateway <-> local VaquitaPro API',
      () async {
    final baseUrl = Platform.environment['VAQUITA_TEST_API_URL'];
    if (baseUrl == null || baseUrl.isEmpty) {
      return;
    }

    final config = SyncConfig(baseUrl: baseUrl);
    final clientA = AppDependencies.inMemory();
    final check = await clientA.syncGateway.checkHealth(config);
    expect(check.ok, isTrue);

    final group = await clientA.createGroup(
      name: 'Prueba Local E2E',
      currency: CurrencyCode.cop,
      memberNames: const ['Mateo', 'Valentina', 'Camila'],
    );
    final m = group.members;

    await clientA.addExpense(
      groupId: group.id,
      description: 'Hotel',
      amountMinor: 300000,
      paidByMemberId: m[0].id,
      splitType: SplitType.equal,
      participantIds: m.map((e) => e.id).toList(),
    );

    final pushed = await clientA.syncWithNeon.pushAll(config);
    expect(pushed, 1);

    final clientB = AppDependencies.inMemory();
    final pulled = await clientB.syncWithNeon.pullAll(config);
    expect(pulled, greaterThanOrEqualTo(1));

    final summaryB = await clientB.computeGroupSummary(group.id);
    expect(summaryB.totalSpentMinor, 300000);
  });
}
