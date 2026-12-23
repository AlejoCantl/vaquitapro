import '../entities/models.dart';

/// Interface Segregation Principle (I) & Dependency Inversion Principle (D):
/// Small, focused contracts owned by the domain layer. Data implementations
/// (SQLite, InMemory, Neon HTTP API) depend on these contracts—never the reverse.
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
  Future<bool> checkHealth(String baseUrl);
  Future<void> pushGroupSnapshot(String baseUrl, Group group);
  Future<List<Group>> fetchGroups(String baseUrl);
}
