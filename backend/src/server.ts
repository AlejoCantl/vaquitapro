import { createApp } from './app.ts';
import { InMemoryGroupSnapshotRepository } from './repositories/in_memory_repository.ts';
import { NeonPostgresRepository } from './repositories/neon_postgres_repository.ts';

const port = Number(process.env.PORT ?? 8080);
const databaseUrl = process.env.DATABASE_URL?.trim();

const repository = databaseUrl
  ? new NeonPostgresRepository(databaseUrl)
  : new InMemoryGroupSnapshotRepository();

const storageMode = databaseUrl ? 'neon-postgres' : 'in-memory';

await repository.init();

const server = createApp(repository, storageMode);
server.listen(port, '0.0.0.0', () => {
  console.log(`VaquitaPro API listening on :${port} (storage=${storageMode})`);
});
