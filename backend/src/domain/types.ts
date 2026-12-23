export interface MemberDto {
  id: string;
  groupId: string;
  name: string;
}

export interface SplitAllocationDto {
  memberId: string;
  amountMinor: number;
}

export interface ExpenseDto {
  id: string;
  groupId: string;
  description: string;
  amountMinor: number;
  paidByMemberId: string;
  splitType: 'equal' | 'percentage' | 'exact';
  allocations: SplitAllocationDto[];
  createdAt: string;
}

export interface GroupSnapshotDto {
  id: string;
  name: string;
  currency: 'COP' | 'USD' | 'EUR';
  createdAt: string;
  members: MemberDto[];
  expenses: ExpenseDto[];
}

/**
 * Dependency Inversion (D) & Interface Segregation (I):
 * API controllers depend strictly on this repository contract.
 */
export interface GroupSnapshotRepository {
  init(): Promise<void>;
  listAll(): Promise<GroupSnapshotDto[]>;
  upsertSnapshot(group: GroupSnapshotDto): Promise<void>;
  deleteById(groupId: string): Promise<boolean>;
}
