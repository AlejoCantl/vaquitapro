import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class SqliteDatabaseHelper {
  SqliteDatabaseHelper({this.dbName = 'vaquitapro.db'});

  final String dbName;
  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, dbName);
    _db = await openDatabase(
      fullPath,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE groups (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            currency TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE members (
            id TEXT PRIMARY KEY,
            group_id TEXT NOT NULL,
            name TEXT NOT NULL,
            FOREIGN KEY (group_id) REFERENCES groups(id) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE expenses (
            id TEXT PRIMARY KEY,
            group_id TEXT NOT NULL,
            description TEXT NOT NULL,
            amount_minor INTEGER NOT NULL,
            paid_by_member_id TEXT NOT NULL,
            split_type TEXT NOT NULL,
            created_at TEXT NOT NULL,
            FOREIGN KEY (group_id) REFERENCES groups(id) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE expense_splits (
            expense_id TEXT NOT NULL,
            member_id TEXT NOT NULL,
            amount_minor INTEGER NOT NULL,
            PRIMARY KEY (expense_id, member_id),
            FOREIGN KEY (expense_id) REFERENCES expenses(id) ON DELETE CASCADE
          )
        ''');

        await db.execute('CREATE INDEX idx_members_group ON members(group_id)');
        await db.execute('CREATE INDEX idx_expenses_group ON expenses(group_id)');
      },
    );
    return _db!;
  }
}
