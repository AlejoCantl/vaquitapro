import '../entities/models.dart';
import '../errors/domain_exception.dart';
import '../repositories/contracts.dart';
import '../services/debt_simplifier.dart';
import '../strategies/split_strategy.dart';

String _generateId(String prefix) {
  final micros = DateTime.now().microsecondsSinceEpoch;
  return '${prefix}_${micros.toRadixString(36)}';
}

class CreateGroupUseCase {
  const CreateGroupUseCase(this._groupWriter);

  final GroupWriter _groupWriter;

  Future<Group> call({
    required String name,
    required CurrencyCode currency,
    required List<String> memberNames,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const DomainException('El nombre de la vaquita no puede estar vacío.');
    }

    final cleanMembers = memberNames
        .map((n) => n.trim())
        .where((n) => n.isNotEmpty)
        .toList();
    if (cleanMembers.length < 2) {
      throw const DomainException('Agrega al menos 2 integrantes para crear una vaquita.');
    }

    final groupId = _generateId('grp');
    final members = <Member>[];
    for (int i = 0; i < cleanMembers.length; i++) {
      members.add(
        Member(
          id: '${groupId}_m$i',
          groupId: groupId,
          name: cleanMembers[i],
        ),
      );
    }

    final group = Group(
      id: groupId,
      name: trimmedName,
      currency: currency,
      createdAt: DateTime.now().toUtc(),
      members: members,
    );
    await _groupWriter.saveGroup(group);
    return group;
  }
}

class AddMemberUseCase {
  const AddMemberUseCase(this._groupReader, this._groupWriter);

  final GroupReader _groupReader;
  final GroupWriter _groupWriter;

  Future<Member> call({
    required String groupId,
    required String memberName,
  }) async {
    final clean = memberName.trim();
    if (clean.isEmpty) {
      throw const DomainException('El nombre del integrante no puede estar vacío.');
    }
    final group = await _groupReader.getGroupById(groupId);
    if (group == null) {
      throw const EntityNotFoundException('La vaquita no existe.');
    }

    final member = Member(
      id: _generateId('mem'),
      groupId: groupId,
      name: clean,
    );
    await _groupWriter.addMember(member);
    return member;
  }
}

class AddExpenseUseCase {
  const AddExpenseUseCase({
    required this.groupReader,
    required this.expenseWriter,
    required this.strategyRegistry,
  });

  final GroupReader groupReader;
  final ExpenseWriter expenseWriter;
  final SplitStrategyRegistry strategyRegistry;

  Future<Expense> call({
    required String groupId,
    required String description,
    required int amountMinor,
    required String paidByMemberId,
    required SplitType splitType,
    required List<String> participantIds,
    Map<String, num> splitInputs = const {},
  }) async {
    final cleanDesc = description.trim();
    if (cleanDesc.isEmpty) {
      throw const DomainException('Ingresa una descripción para el gasto.');
    }

    final group = await groupReader.getGroupById(groupId);
    if (group == null) {
      throw const EntityNotFoundException('La vaquita no existe.');
    }

    final validMemberIds = group.members.map((m) => m.id).toSet();
    if (!validMemberIds.contains(paidByMemberId)) {
      throw const DomainException('Quien pagó debe pertenecer al grupo.');
    }

    for (final pid in participantIds) {
      if (!validMemberIds.contains(pid)) {
        throw const DomainException('Todos los participantes deben pertenecer al grupo.');
      }
    }

    final strategy = strategyRegistry.resolve(splitType);
    final allocations = strategy.allocate(
      totalAmountMinor: amountMinor,
      memberIds: participantIds,
      inputs: splitInputs,
    );

    final expense = Expense(
      id: _generateId('exp'),
      groupId: groupId,
      description: cleanDesc,
      amountMinor: amountMinor,
      paidByMemberId: paidByMemberId,
      splitType: splitType,
      allocations: allocations,
      createdAt: DateTime.now().toUtc(),
    );

    await expenseWriter.saveExpense(expense);
    return expense;
  }
}

class DeleteExpenseUseCase {
  const DeleteExpenseUseCase(this._expenseWriter);

  final ExpenseWriter _expenseWriter;

  Future<void> call(String expenseId) => _expenseWriter.deleteExpense(expenseId);
}

class ComputeGroupSummaryUseCase {
  const ComputeGroupSummaryUseCase({
    required this.groupReader,
    required this.expenseReader,
    required this.debtSimplifier,
  });

  final GroupReader groupReader;
  final ExpenseReader expenseReader;
  final DebtSimplifier debtSimplifier;

  Future<GroupSummary> call(String groupId) async {
    final group = await groupReader.getGroupById(groupId);
    if (group == null) {
      throw const EntityNotFoundException('La vaquita no existe.');
    }
    final expenses = await expenseReader.getExpensesByGroup(groupId);
    final hydrated = group.copyWith(expenses: expenses);

    final totalSpent = expenses.fold<int>(0, (acc, e) => acc + e.amountMinor);
    final balances = debtSimplifier.computeBalances(
      members: hydrated.members,
      expenses: expenses,
    );
    final transfers = debtSimplifier.simplifyDebts(balances);

    return GroupSummary(
      group: hydrated,
      totalSpentMinor: totalSpent,
      balances: balances,
      transfers: transfers,
    );
  }
}

class SyncWithNeonUseCase {
  const SyncWithNeonUseCase({
    required this.groupReader,
    required this.expenseReader,
    required this.groupWriter,
    required this.expenseWriter,
    required this.syncGateway,
  });

  final GroupReader groupReader;
  final ExpenseReader expenseReader;
  final GroupWriter groupWriter;
  final ExpenseWriter expenseWriter;
  final SyncGateway syncGateway;

  Future<int> pushAll(SyncConfig config) async {
    final groups = await groupReader.getAllGroups();
    for (final g in groups) {
      final expenses = await expenseReader.getExpensesByGroup(g.id);
      await syncGateway.pushGroupSnapshot(config, g.copyWith(expenses: expenses));
    }
    return groups.length;
  }

  Future<int> pullAll(SyncConfig config) async {
    final remoteGroups = await syncGateway.fetchGroups(config);
    for (final group in remoteGroups) {
      await groupWriter.saveGroup(group);
      for (final expense in group.expenses) {
        await expenseWriter.saveExpense(expense);
      }
    }
    return remoteGroups.length;
  }
}
