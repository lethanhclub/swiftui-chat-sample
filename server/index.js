// Minimal chat server for local testing. History lives in memory and resets on restart.
//   GET  /conversations
//   GET  /conversations/:id/messages?before=<ms>&limit=<n>
//   WS   /ws   frames: {type:"message", message} | {type:"typing", conversationID, userID, isTyping}
import http from 'node:http';
import { randomUUID } from 'node:crypto';
import { WebSocketServer } from 'ws';

const PORT = Number(process.env.PORT ?? 8080);

const conversations = [
  { id: 'general', title: 'General' },
  { id: 'mobile', title: 'Mobile Team' },
];

const history = new Map(conversations.map((c) => [c.id, []]));
history.get('general').push({
  id: randomUUID(),
  conversationID: 'general',
  senderID: 'server',
  text: 'Welcome! Open the app on two simulators to chat between them.',
  sentAt: Date.now(),
  status: 'sent',
});

function sendJSON(res, status, body) {
  res.writeHead(status, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify(body));
}

const server = http.createServer((req, res) => {
  const url = new URL(req.url, `http://${req.headers.host}`);

  if (req.method === 'GET' && url.pathname === '/conversations') {
    return sendJSON(
      res,
      200,
      conversations.map((c) => ({ ...c, lastMessage: history.get(c.id).at(-1) ?? null, unreadCount: 0 })),
    );
  }

  const match = url.pathname.match(/^\/conversations\/([^/]+)\/messages$/);
  if (req.method === 'GET' && match) {
    const list = history.get(match[1]);
    if (!list) return sendJSON(res, 404, { error: 'conversation_not_found' });
    const before = Number(url.searchParams.get('before') ?? Number.MAX_SAFE_INTEGER);
    const limit = Math.min(Number(url.searchParams.get('limit') ?? 30), 100);
    return sendJSON(res, 200, list.filter((m) => m.sentAt < before).slice(-limit));
  }

  sendJSON(res, 404, { error: 'not_found' });
});

const wss = new WebSocketServer({ server, path: '/ws' });

function broadcast(event, except) {
  const data = JSON.stringify(event);
  for (const client of wss.clients) {
    if (client !== except && client.readyState === client.OPEN) client.send(data);
  }
}

wss.on('connection', (socket) => {
  socket.on('message', (raw) => {
    let event;
    try {
      event = JSON.parse(raw);
    } catch {
      return;
    }

    if (event.type === 'message') {
      const incoming = event.message ?? {};
      const list = history.get(incoming.conversationID);
      if (!list || typeof incoming.text !== 'string' || typeof incoming.id !== 'string') return;
      const message = { ...incoming, status: 'sent' };
      // A retried message keeps its id, so store it once but still echo it as an ack.
      if (!list.some((m) => m.id === message.id)) list.push(message);
      broadcast({ type: 'message', message });
    } else if (event.type === 'typing') {
      broadcast(event, socket);
    }
  });
});

server.listen(PORT, () => {
  console.log(`Chat server on http://localhost:${PORT} (WebSocket at /ws)`);
});
