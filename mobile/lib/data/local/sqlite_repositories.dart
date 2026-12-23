import 'package:sqflite/sqflite.dart';

import '../../domain/entities/models.dart';
import '../../domain/repositories/contracts.dart';
import 'sqlite_database.dart';

/// Liskov Substitution Principle (L):
/// SQLite-backed implementation fulfilling the exact same contracts as
/// [InMemoryVaquitaStore] with transactional durability on Android.
class SqliteVaquitaRepository
    implements GroupReader, GroupWriter, ExpenseReader, ExpenseWriter {
  SqliteVaquitaRepository(this._dbHelper);

  final SqliteDatabaseHelper _dbHelper;

  @override
  Future<List<Group>> getAllGroups() async {
    final db = await _dbHelper.database;
    final groupRows = await db.query('groups', orderBy: 'created_at DESC');
    final result = <Group>[];
    for (final row in groupRows) {
      final id = row['id'] as String;
      final members = await _loadMembers(db, id);
      final expenses = await _loadExpenses(db, id);
      result.add(
        Group(
          id: id,
          name: row['name'] as String,
          currency: CurrencyCode.fromCode(row['currency'] as String),
          createdAt: DateTime.parse(row['created_at'] as String),
          members: members,
          expenses: expenses,
        ),
      );
    }
    return result;
  }

  @override
  Future<Group?> getGroupById(String groupId) async {
    final db = await _dbHelper.database;
    final rows = await db.query('groups', where: 'id = ?', whereArgs: [groupId]);
    if (rows.isEmpty) return null;
    final row = rows.first;
    final members = await _loadMembers(db, groupId);
    final expenses = await _loadExpenses(db, groupId);
    return Group(
      id: groupId,
      name: row['name'] as String,
      currency: CurrencyCode.fromCode(row['currency'] as String),
      createdAt: DateTime.parse(row['created_at'] as String),
      members: members,
      expenses: expenses,
    );
  }

  @override
  Future<void> saveGroup(Group group) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      await txn.insert(
        'groups',
        {
          'id': group.id,
          'name': group.name,
          'currency': group.currency.code,
          'created_at': group.createdAt.toUtc().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (final member in group.members) {
        await txn.insert(
          'members',
          {
            'id': member.id,
            'group_id': group.id,
            'name': member.name,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  @override
  Future<void> addMember(Member member) async {
    final db = await _dbHelper.database;
    await db.insert(
      'members',
      {
        'id': member.id,
        'group_id': member.groupId,
        'name': member.name,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteGroup(String groupId) async {
    final db = await _dbHelper.database;
    await db.delete('groups', where: 'id = ?', whereArgs: [groupId]);
  }

  @override
  Future<List<Expense>> getExpensesByGroup(String groupId) async {
    final db = await _dbHelper.database;
    return _loadExpenses(db, groupId);
  }

  @override
  Future<void> saveExpense(Expense expense) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      await txn.insert(
        'expenses',
        {
          'id': expense.id,
          'group_id': expense.groupId,
          'description': expense.description,
          'amount_minor': expense.amountMinor,
          'paid_by_member_id': expense.paidByMemberId,
          'split_type': expense.splitType.id,
          'created_at': expense.createdAt.toUtc().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      await txn.delete(
        'expense_splits',
        where: 'expense_id = ?',
        whereArgs: [expense.id],
      );

      for (final alloc in expense.allocations) {
        await txn.insert(
          'expense_splits',
          {
            'expense_id': expense.id,
            'member_id': alloc.memberId,
            'amount_minor': alloc.amountMinor,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  @override
  Future<void> deleteExpense(String expenseId) async {
    final db = await _dbHelper.database;
    await db.delete('expenses', where: 'id = ?', whereArgs: [expenseId]);
  }

  Future<List<Member>> _loadMembers(Database db, String groupId) async {
    final rows = await db.query(
      'members',
      where: 'group_id = ?',
      whereArgs: [groupId],
      orderBy: 'rowid ASC',
    );
    return rows
        .map(
          (r) => Member(
            id: r['id'] as String,
            groupId: r['group_id'] as String,
            name: r['name'] as String,
          ),
        )
        .toList();
  }

  Future<List<Expense>> _loadExpenses(Database db, String groupId) async {
    final expRows = await db.query(
      'expenses',
      where: 'group_id = ?',
      whereArgs: [groupId],
      orderBy: 'created_at DESC',
    );

    final expenses = <Expense>[];
    for (final row in expRows) {
      final expId = row['id'] as String;
      final splitRows = await db.query(
        'expense_splits',
        where: 'expense_id = ?',
        whereArgs: [expId],
      );
      expenses.add(
        Expense(
          id: expId,
          groupId: groupId,
          description: row['description'] as String,
          amountMinor: (row['amount_minor'] as num).toInt(),
          paidByMemberId: row['paid_by_member_id'] as String,
          splitType: SplitType.fromId(row['split_type'] as String),
          allocations: splitRows
              .map(
                (s) => SplitAllocation(
                  memberId: s['member_id'] as String,
                  amountMinor: (s['amount_minor'] as num).toInt(),
                ),
              )
              .toList(),
          createdAt: DateTime.parse(row['created_at'] as String),
        ),
      );
    }
    return expenses;
  }
}
