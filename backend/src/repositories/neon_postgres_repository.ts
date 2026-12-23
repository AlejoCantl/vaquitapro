import { readFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Pool } from 'pg';
import type {
  ExpenseDto,
  GroupSnapshotDto,
  GroupSnapshotRepository,
  MemberDto,
  SplitAllocationDto,
} from '../domain/types.ts';

const __dirname = dirname(fileURLToPath(import.meta.url));

/**
 * Liskov Substitution (L):
 * Production Neon Serverless PostgreSQL implementation using transactional upserts.
 */
export class NeonPostgresRepository implements GroupSnapshotRepository {
  private readonly pool: Pool;

  constructor(databaseUrl: string) {
    this.pool = new Pool({
      connectionString: databaseUrl,
      ssl: databaseUrl.includes('localhost') ? false : { rejectUnauthorized: true },
      max: 5,
    });
  }

  async init(): Promise<void> {
    const schemaPath = resolve(__dirname, '../../db/schema.sql');
    const sql = await readFile(schemaPath, 'utf8');
    await this.pool.query(sql);
  }

  async listAll(): Promise<GroupSnapshotDto[]> {
    const groupsRes = await this.pool.query<{
      id: string;
      name: string;
      currency: 'COP' | 'USD' | 'EUR';
      created_at: Date;
    }>('SELECT id, name, currency, created_at FROM groups ORDER BY created_at DESC');

    const results: GroupSnapshotDto[] = [];
    for (const g of groupsRes.rows) {
      const membersRes = await this.pool.query<{
        id: string;
        group_id: string;
        name: string;
      }>('SELECT id, group_id, name FROM members WHERE group_id = $1', [g.id]);

      const expensesRes = await this.pool.query<{
        id: string;
        group_id: string;
        description: string;
        amount_minor: string;
        paid_by_member_id: string;
        split_type: 'equal' | 'percentage' | 'exact';
        created_at: Date;
      }>(
        'SELECT id, group_id, description, amount_minor, paid_by_member_id, split_type, created_at FROM expenses WHERE group_id = $1 ORDER BY created_at DESC',
        [g.id],
      );

      const expenses: ExpenseDto[] = [];
      for (const e of expensesRes.rows) {
        const splitsRes = await this.pool.query<{
          member_id: string;
          amount_minor: string;
        }>('SELECT member_id, amount_minor FROM expense_splits WHERE expense_id = $1', [e.id]);

        const allocations: SplitAllocationDto[] = splitsRes.rows.map((s) => ({
          memberId: s.member_id,
          amountMinor: Number(s.amount_minor),
        }));

        expenses.push({
          id: e.id,
          groupId: e.group_id,
          description: e.description,
          amountMinor: Number(e.amount_minor),
          paidByMemberId: e.paid_by_member_id,
          splitType: e.split_type,
          allocations,
          createdAt: e.created_at.toISOString(),
        });
      }

      const members: MemberDto[] = membersRes.rows.map((m) => ({
        id: m.id,
        groupId: m.group_id,
        name: m.name,
      }));

      results.push({
        id: g.id,
        name: g.name,
        currency: g.currency,
        createdAt: g.created_at.toISOString(),
        members,
        expenses,
      });
    }
    return results;
  }

  async upsertSnapshot(group: GroupSnapshotDto): Promise<void> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      await client.query(
        `INSERT INTO groups (id, name, currency, created_at, updated_at)
         VALUES ($1, $2, $3, $4, NOW())
         ON CONFLICT (id) DO UPDATE
           SET name = EXCLUDED.name,
               currency = EXCLUDED.currency,
               updated_at = NOW()`,
        [group.id, group.name, group.currency, group.createdAt],
      );

      for (const m of group.members) {
        await client.query(
          `INSERT INTO members (id, group_id, name)
           VALUES ($1, $2, $3)
           ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name`,
          [m.id, group.id, m.name],
        );
      }

      for (const e of group.expenses) {
        await client.query(
          `INSERT INTO expenses (id, group_id, description, amount_minor, paid_by_member_id, split_type, created_at)
           VALUES ($1, $2, $3, $4, $5, $6, $7)
           ON CONFLICT (id) DO UPDATE
             SET description = EXCLUDED.description,
                 amount_minor = EXCLUDED.amount_minor,
                 paid_by_member_id = EXCLUDED.paid_by_member_id,
                 split_type = EXCLUDED.split_type`,
          [
            e.id,
            group.id,
            e.description,
            e.amountMinor,
            e.paidByMemberId,
            e.splitType,
            e.createdAt,
          ],
        );

        await client.query('DELETE FROM expense_splits WHERE expense_id = $1', [e.id]);
        for (const alloc of e.allocations) {
          await client.query(
            `INSERT INTO expense_splits (expense_id, member_id, amount_minor)
             VALUES ($1, $2, $3)`,
            [e.id, alloc.memberId, alloc.amountMinor],
          );
        }
      }

      await client.query('COMMIT');
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async deleteById(groupId: string): Promise<boolean> {
    const res = await this.pool.query('DELETE FROM groups WHERE id = $1', [groupId]);
    return (res.rowCount ?? 0) > 0;
  }
}
