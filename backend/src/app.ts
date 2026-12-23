import { createServer, type IncomingMessage, type ServerResponse } from 'node:http';
import type { GroupSnapshotDto, GroupSnapshotRepository } from './domain/types.ts';

function sendJson(res: ServerResponse, status: number, payload: unknown): void {
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET,PUT,DELETE,OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type,Authorization',
  });
  res.end(JSON.stringify(payload));
}

async function readJsonBody<T>(req: IncomingMessage): Promise<T> {
  const chunks: Buffer[] = [];
  for await (const chunk of req) {
    chunks.push(typeof chunk === 'string' ? Buffer.from(chunk) : chunk);
  }
  const raw = Buffer.concat(chunks).toString('utf8');
  return JSON.parse(raw) as T;
}

export function createApp(repository: GroupSnapshotRepository, storageMode: string) {
  return createServer(async (req, res) => {
    const method = req.method ?? 'GET';
    const url = new URL(req.url ?? '/', 'http://localhost');

    if (method === 'OPTIONS') {
      sendJson(res, 204, {});
      return;
    }

    try {
      if (method === 'GET' && url.pathname === '/health') {
        sendJson(res, 200, { ok: true, service: 'vaquitapro-neon-api', storage: storageMode });
        return;
      }

      if (method === 'GET' && url.pathname === '/api/groups') {
        const groups = await repository.listAll();
        sendJson(res, 200, { groups });
        return;
      }

      const snapshotMatch = url.pathname.match(/^\/api\/groups\/([^/]+)\/snapshot$/);
      if (method === 'PUT' && snapshotMatch) {
        const groupId = decodeURIComponent(snapshotMatch[1]);
        const body = await readJsonBody<GroupSnapshotDto>(req);
        if (!body || !body.name || !Array.isArray(body.members)) {
          sendJson(res, 400, { error: 'Payload de grupo inválido.' });
          return;
        }
        await repository.upsertSnapshot({ ...body, id: groupId });
        sendJson(res, 200, { ok: true, id: groupId });
        return;
      }

      const deleteMatch = url.pathname.match(/^\/api\/groups\/([^/]+)$/);
      if (method === 'DELETE' && deleteMatch) {
        const groupId = decodeURIComponent(deleteMatch[1]);
        const deleted = await repository.deleteById(groupId);
        sendJson(res, deleted ? 200 : 404, { deleted });
        return;
      }

      sendJson(res, 404, { error: 'Ruta no encontrada.' });
    } catch (err) {
      const message = err instanceof Error ? err.message : 'Error interno del servidor';
      sendJson(res, 500, { error: message });
    }
  });
}
