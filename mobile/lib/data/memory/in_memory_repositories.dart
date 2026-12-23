import '../../domain/entities/models.dart';
import '../../domain/repositories/contracts.dart';

/// Liskov Substitution Principle (L):
/// Drop-in in-memory implementation adhering strictly to the same contracts
/// as [SqliteGroupRepository] and [SqliteExpenseRepository].
class InMemoryVaquitaStore implements GroupReader, GroupWriter, ExpenseReader, ExpenseWriter {
  final Map<String, Group> _groups = {};
  final Map<String, List<Member>> _membersByGroup = {};
  final Map<String, List<Expense>> _expensesByGroup = {};

  @override
  Future<List<Group>> getAllGroups() async {
    final list = _groups.values.map(_hydrate).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<Group?> getGroupById(String groupId) async {
    final g = _groups[groupId];
    return g == null ? null : _hydrate(g);
  }

  @override
  Future<void> saveGroup(Group group) async {
    _groups[group.id] = group;
    _membersByGroup[group.id] = List<Member>.from(group.members);
    if (group.expenses.isNotEmpty) {
      _expensesByGroup[group.id] = List<Expense>.from(group.expenses);
    } else {
      _expensesByGroup.putIfAbsent(group.id, () => []);
    }
  }

  @override
  Future<void> addMember(Member member) async {
    final list = _membersByGroup.putIfAbsent(member.groupId, () => []);
    if (!list.any((m) => m.id == member.id)) {
      list.add(member);
    }
  }

  @override
  Future<void> deleteGroup(String groupId) async {
    _groups.remove(groupId);
    _membersByGroup.remove(groupId);
    _expensesByGroup.remove(groupId);
  }

  @override
  Future<List<Expense>> getExpensesByGroup(String groupId) async {
    final list = List<Expense>.from(_expensesByGroup[groupId] ?? const [])
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<void> saveExpense(Expense expense) async {
    final list = _expensesByGroup.putIfAbsent(expense.groupId, () => []);
    list.removeWhere((e) => e.id == expense.id);
    list.add(expense);
  }

  @override
  Future<void> deleteExpense(String expenseId) async {
    for (final list in _expensesByGroup.values) {
      list.removeWhere((e) => e.id == expenseId);
    }
  }

  Group _hydrate(Group base) {
    return base.copyWith(
      members: List<Member>.unmodifiable(_membersByGroup[base.id] ?? base.members),
      expenses: List<Expense>.unmodifiable(_expensesByGroup[base.id] ?? const []),
    );
  }
}
