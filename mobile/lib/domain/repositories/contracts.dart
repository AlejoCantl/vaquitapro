import '../entities/models.dart';

class SyncConfig {
  const SyncConfig({
    required this.baseUrl,
    this.bearerToken = '',
  });

  final String baseUrl;
  final String bearerToken;
}

class SyncCheckResult {
  const SyncCheckResult({
    required this.ok,
    required this.message,
  });

  final bool ok;
  final String message;
}

/// Interface Segregation Principle (I) & Dependency Inversion Principle (D):
/// Small, focused contracts owned by the domain layer. Data implementations
/// (SQLite, InMemory, Neon Node API, Neon Data API) depend on these contracts.
abstract interface class GroupReader {
  Future<List<Group>> getAllGroups();
  Future<Group?> getGroupById(String groupId);
}

abstract interface class GroupWriter {
  Future<void> saveGroup(Group group);
  Future<void> addMember(Member member);
  Future<void> deleteGroup(String groupId);
}

abstract interface class ExpenseReader {
  Future<List<Expense>> getExpensesByGroup(String groupId);
}

abstract interface class ExpenseWriter {
  Future<void> saveExpense(Expense expense);
  Future<void> deleteExpense(String expenseId);
}

abstract interface class SyncGateway {
  Future<SyncCheckResult> checkHealth(SyncConfig config);
  Future<void> pushGroupSnapshot(SyncConfig config, Group group);
  Future<List<Group>> fetchGroups(SyncConfig config);
}
