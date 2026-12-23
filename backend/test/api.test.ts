import assert from 'node:assert/strict';
import test from 'node:test';
import { createApp } from '../src/app.ts';
import { InMemoryGroupSnapshotRepository } from '../src/repositories/in_memory_repository.ts';

test('VaquitaPro Neon API supports health, snapshot sync, list, and delete', async () => {
  const repo = new InMemoryGroupSnapshotRepository();
  await repo.init();
  const server = createApp(repo, 'in-memory');

  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();
  assert.ok(address && typeof address === 'object');
  const baseUrl = `http://127.0.0.1:${address.port}`;

  try {
    const healthRes = await fetch(`${baseUrl}/health`);
    assert.equal(healthRes.status, 200);
    const healthJson = (await healthRes.json()) as { ok: boolean };
    assert.equal(healthJson.ok, true);

    const putRes = await fetch(`${baseUrl}/api/groups/grp_test/snapshot`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        id: 'grp_test',
        name: 'Viaje Santa Marta',
        currency: 'COP',
        createdAt: '2026-12-23T13:00:00.000Z',
        members: [
          { id: 'm1', groupId: 'grp_test', name: 'Ana' },
          { id: 'm2', groupId: 'grp_test', name: 'Luis' },
        ],
        expenses: [
          {
            id: 'e1',
            groupId: 'grp_test',
            description: 'Hotel',
            amountMinor: 200000,
            paidByMemberId: 'm1',
            splitType: 'equal',
            allocations: [
              { memberId: 'm1', amountMinor: 100000 },
              { memberId: 'm2', amountMinor: 100000 },
            ],
            createdAt: '2026-12-23T13:05:00.000Z',
          },
        ],
      }),
    });
    assert.equal(putRes.status, 200);

    const listRes = await fetch(`${baseUrl}/api/groups`);
    assert.equal(listRes.status, 200);
    const listJson = (await listRes.json()) as { groups: Array<{ id: string; name: string }> };
    assert.equal(listJson.groups.length, 1);
    assert.equal(listJson.groups[0].name, 'Viaje Santa Marta');

    const delRes = await fetch(`${baseUrl}/api/groups/grp_test`, { method: 'DELETE' });
    assert.equal(delRes.status, 200);
  } finally {
    server.close();
  }
});
