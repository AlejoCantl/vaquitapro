import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vaquitapro/core/di/service_locator.dart';
import 'package:vaquitapro/domain/entities/models.dart';

void main() {
  test('E2E HTTP sync: Flutter NeonApiSyncGateway <-> local VaquitaPro API',
      () async {
    final baseUrl = Platform.environment['VAQUITA_TEST_API_URL'];
    if (baseUrl == null || baseUrl.isEmpty) {
      return;
    }

    // Client A creates a group + 2 expenses locally and pushes to the local API
    final clientA = AppDependencies.inMemory();
    final healthy = await clientA.syncGateway.checkHealth(baseUrl);
    expect(healthy, isTrue);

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

    await clientA.addExpense(
      groupId: group.id,
      description: 'Cena',
      amountMinor: 90000,
      paidByMemberId: m[1].id,
      splitType: SplitType.percentage,
      participantIds: m.map((e) => e.id).toList(),
      splitInputs: {m[0].id: 50, m[1].id: 25, m[2].id: 25},
    );

    final pushed = await clientA.syncWithNeon.pushAll(baseUrl);
    expect(pushed, 1);

    // Client B starts completely empty, pulls from API, and computes identical settlements
    final clientB = AppDependencies.inMemory();
    final pulled = await clientB.syncWithNeon.pullAll(baseUrl);
    expect(pulled, greaterThanOrEqualTo(1));

    final summaryA = await clientA.computeGroupSummary(group.id);
    final summaryB = await clientB.computeGroupSummary(group.id);

    expect(summaryB.group.name, summaryA.group.name);
    expect(summaryB.totalSpentMinor, 390000);
    expect(summaryB.transfers.length, summaryA.transfers.length);
    for (int i = 0; i < summaryA.transfers.length; i++) {
      expect(summaryB.transfers[i].fromMember.name,
          summaryA.transfers[i].fromMember.name);
      expect(summaryB.transfers[i].toMember.name,
          summaryA.transfers[i].toMember.name);
      expect(summaryB.transfers[i].amountMinor,
          summaryA.transfers[i].amountMinor);
    }
  });
}
