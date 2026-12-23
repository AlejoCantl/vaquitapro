import type { GroupSnapshotDto, GroupSnapshotRepository } from '../domain/types.ts';

export class InMemoryGroupSnapshotRepository implements GroupSnapshotRepository {
  private readonly store = new Map<string, GroupSnapshotDto>();

  async init(): Promise<void> {}

  async listAll(): Promise<GroupSnapshotDto[]> {
    return Array.from(this.store.values()).sort((a, b) =>
      b.createdAt.localeCompare(a.createdAt),
    );
  }

  async upsertSnapshot(group: GroupSnapshotDto): Promise<void> {
    this.store.set(group.id, structuredClone(group));
  }

  async deleteById(groupId: string): Promise<boolean> {
    return this.store.delete(groupId);
  }
}
