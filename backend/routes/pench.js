const express = require('express');
const jwt = require('jsonwebtoken');
const mongoose = require('mongoose');

// Gulabi Pench multiplayer. Rooms live in memory, so run ONE server instance.
// Phones poll /sync; the server moves the kites and decides every cut.
const router = express.Router();
const rooms = new Map();
const KITES = [[1.0, 1.0], [1.3, 0.85], [0.85, 1.3], [1.15, 1.05], [0.95, 1.2], [1.4, 0.75]]; // [speed, sharp]
const stats = (i) => [KITES[i % 6][0] * [1, 1.1, 0.9][Math.floor(i / 6)], KITES[i % 6][1] * [1, 0.9, 1.1][Math.floor(i / 6)]];
const ANCHORS = [0.12, 0.88, 0.37, 0.63, 0.25, 0.75, 0.5, 0.05];
const WIN = 5, MAX = 8, TICK = 50;

// Token check without a database read, because sync is called many times a second
const auth = (req, res, next) => {
  try {
    const token = (req.headers.authorization || '').replace('Bearer ', '');
    req.uid = String(jwt.verify(token, process.env.JWT_SECRET || 'gulabi_charkhi_secret_key_2024').id);
    next();
  } catch (_) {
    res.status(401).json({ success: false, message: 'Please login again.' });
  }
};

const fail = (res, message, status = 400) => res.status(status).json({ success: false, message });
const clamp = (v, lo, hi, d) => (Number.isFinite(v) ? Math.min(hi, Math.max(lo, v)) : d);

function freeSlot(room) {
  const used = new Set([...room.players.values()].map((p) => p.slot));
  return [...Array(30).keys()].find((s) => !used.has(s));
}

function place(p) {
  Object.assign(p, { x: 0.2 + p.slot * 0.2, y: 0.4, tx: 0.2 + p.slot * 0.2, ty: 0.4, hp: 1, safe: 2, len: 0.45 });
}

function addPlayer(room, uid, body) {
  const old = room.players.get(uid);
  const p = {
    id: uid,
    slot: old ? old.slot : freeSlot(room),
    name: String(body.name || 'Player').slice(0, 16),
    kite: Math.round(clamp(body.kite, 0, 17, 0)),
    manjha: Math.round(clamp(body.manjha, 0, 5, 1)),
    side: old ? old.side : '',
    score: old ? old.score : 0,
    lost: old ? old.lost : 0,
    device: String(body.device || ''),
    pull: false,
    loose: false,
    seen: Date.now(),
  };
  place(p);
  room.players.set(uid, p);
  return p;
}

// Which team of this LIVE match the user belongs to ('' = none)
async function matchRole(matchId, uid) {
  if (!mongoose.isValidObjectId(matchId)) return null;
  const Battle = require('../models/Battle');
  const User = require('../models/User');
  const Team = require('../models/Team');
  const [b, u] = await Promise.all([Battle.findById(matchId).lean(), User.findById(uid).select('team').lean()]);
  if (!b || !u || b.status !== 'live') return null;
  const is = (x, y) => !!x && !!y && String(x) === String(y);
  let side = '';
  if (is(u.team, b.challengerTeam) || is(uid, b.challengerCaptain)) side = 'challenger';
  else if (is(u.team, b.opponentTeam) || is(uid, b.opponentCaptain)) side = 'opponent';
  if (!side) return null;
  const team = await Team.findById(side === 'challenger' ? b.challengerTeam : b.opponentTeam).select('name captain').lean();
  const captain = is(uid, b[`${side}Captain`]) || is(uid, team && team.captain);
  return { side, captain, team: (team && team.name) || side, teamId: String(side === 'challenger' ? b.challengerTeam : b.opponentTeam) };
}

// Team score and every player's won / lost kites, read from the saved match
async function loadScore(room) {
  const Battle = require('../models/Battle');
  const b = await Battle.findById(room.matchId)
    .populate('challengerTeam', 'name').populate('opponentTeam', 'name').lean();
  if (!b) return;
  const board = {};
  const row = (id) => (board[String(id)] = board[String(id)] || { won: 0, lost: 0 });
  for (const c of b.cutEvents || []) {
    if (c.status !== 'approved') continue;
    (c.winners || []).forEach((id) => row(id).won++);
    (c.losers || []).forEach((id) => row(id).lost++);
  }
  room.board = board;
  room.live = b.status === 'live';
  room.score = {
    challengerTeam: (b.challengerTeam && b.challengerTeam.name) || 'Team A',
    opponentTeam: (b.opponentTeam && b.opponentTeam.name) || 'Team B',
    challenger: b.challengerCuts || 0,
    opponent: b.opponentCuts || 0,
  };
}

// The server saw the cut itself, so it is saved as approved and the score goes up at once
async function saveCut(room, winner, loser) {
  const Battle = require('../models/Battle');
  const User = require('../models/User');
  const now = new Date();
  const saved = await Battle.findOneAndUpdate(
    { _id: room.matchId, status: 'live' },
    {
      $push: {
        cutEvents: {
          _id: new mongoose.Types.ObjectId(),
          claimedBy: winner.id, claimedByTeam: winner.teamId, claimedByRole: 'player',
          cutPlayer: winner.id, winners: [winner.id], losers: [loser.id],
          status: 'approved', createdAt: now, resolvedAt: now,
        },
      },
      $inc: { [winner.side === 'challenger' ? 'challengerCuts' : 'opponentCuts']: 1 },
    }
  );
  if (saved) {
    await Promise.all([
      User.updateOne({ _id: winner.id }, { $inc: { 'stats.cuts': 1, 'stats.bouts': 1 } }),
      User.updateOne({ _id: loser.id }, { $inc: { 'stats.cutsLost': 1, 'stats.bouts': 1 } }),
    ]);
  }
  await loadScore(room);
}

const view = (room, uid) => ({
  success: true,
  code: room.code,
  status: room.status,
  winner: room.winner,
  host: room.host === uid,
  cuts: room.cuts,
  score: room.score || null,
  bout: room.bout || [],
  me: uid,
  players: [...room.players.values()].map((p) => ({
    id: p.id, name: p.name, kite: p.kite, manjha: p.manjha,
    score: room.match ? ((room.board || {})[p.id] || {}).won || 0 : p.score,
    lost: room.match ? ((room.board || {})[p.id] || {}).lost || 0 : p.lost,
    x: p.x, y: p.y, hp: p.hp, len: p.len, ax: anchor(p)[0],
    side: p.side, team: p.team || '', captain: p.captain === true,
  })),
});

// Open in a browser to check that this file is deployed
router.get('/', (req, res) => res.json({ success: true, message: 'Pench is live' }));

router.post('/rooms', auth, async (req, res) => {
  const { matchId } = req.body;
  if (matchId) {
    try {
      const role = await matchRole(matchId, req.uid);
      if (!role) return fail(res, 'Only players of a live match can fly here.', 403);
      const key = `m${matchId}`;
      let m = rooms.get(key);
      if (!m) rooms.set(key, (m = { code: key, match: true, matchId, bout: null, host: req.uid, status: 'waiting', winner: '', cuts: [], players: new Map() }));
      if (!m.players.has(req.uid) && m.players.size >= 30) return fail(res, 'The sky is full.');
      Object.assign(addPlayer(m, req.uid, req.body), role);
      await loadScore(m);
      return res.json(view(m, req.uid));
    } catch (error) {
      console.error('Pench match join error:', error);
      return fail(res, 'Something went wrong. Try again.', 500);
    }
  }
  if (rooms.size >= 500) return fail(res, 'Server is busy. Try again later.', 503);
  let code;
  do code = String(Math.floor(1000 + Math.random() * 9000)); while (rooms.has(code));
  const room = { code, host: req.uid, status: 'waiting', winner: '', cuts: [], players: new Map() };
  addPlayer(room, req.uid, req.body);
  rooms.set(code, room);
  res.json(view(room, req.uid));
});

router.post('/rooms/:code/join', auth, (req, res) => {
  const room = rooms.get(req.params.code);
  if (!room) return fail(res, 'Room not found.', 404);
  const old = room.players.get(req.uid);
  // one account = one kite: say so clearly when a second phone uses the same login
  if (old && req.body.device && old.device !== String(req.body.device) && Date.now() - old.seen < 5000) {
    return fail(res, 'This account is already in the room. Log in with a different account on this phone.');
  }
  if (!old && room.players.size >= MAX) return fail(res, 'Room is full.');
  addPlayer(room, req.uid, req.body);
  // an invited player has arrived: the match starts by itself
  if (!old && room.status === 'waiting' && room.invited && room.invited.has(req.uid)) {
    room.players.forEach((p) => { p.score = 0; p.lost = 0; place(p); });
    Object.assign(room, { status: 'playing', winner: '' });
  }
  res.json(view(room, req.uid));
});

router.post('/rooms/:code/start', auth, (req, res) => {
  const room = rooms.get(req.params.code);
  if (!room) return fail(res, 'Room not found.', 404);
  if (room.host !== req.uid) return fail(res, 'Only the host can start.', 403);
  if (room.players.size < 2) return fail(res, 'Waiting for one more player.');
  room.players.forEach((p) => { p.score = 0; p.lost = 0; place(p); });
  Object.assign(room, { status: 'playing', winner: '' });
  res.json(view(room, req.uid));
});

// People who can be invited: app users by name (only name and city are sent out)
router.post('/rooms/:code/players', auth, async (req, res) => {
  const room = rooms.get(req.params.code);
  if (!room || room.match || !room.players.has(req.uid)) return fail(res, 'Room not found.', 404);
  try {
    const User = require('../models/User');
    const q = String(req.body.q || '').trim().slice(0, 30).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const users = await User.find({ _id: { $ne: req.uid }, ...(q ? { name: { $regex: q, $options: 'i' } } : {}) })
      .select('name city').sort({ name: 1 }).limit(50).lean();
    res.json({ success: true, users: users.map((u) => ({ id: String(u._id), name: u.name, city: u.city || '' })) });
  } catch (error) {
    console.error('Pench players error:', error);
    fail(res, 'Could not load players.', 500);
  }
});

// Sends the room code to one player as an in-app + push notification
router.post('/rooms/:code/invite', auth, async (req, res) => {
  const room = rooms.get(req.params.code);
  const me = room && !room.match && room.players.get(req.uid);
  if (!me) return fail(res, 'Room not found.', 404);
  const to = String(req.body.userId || '');
  if (!mongoose.isValidObjectId(to) || to === req.uid) return fail(res, 'Choose a player.');
  room.invited = room.invited || new Map();
  if (Date.now() - (room.invited.get(to) || 0) < 20000) return fail(res, 'Invite already sent. Wait a few seconds.');
  room.invited.set(to, Date.now());
  const Notification = require('../models/Notification');
  const sent = await Notification.send(to, 'pench_invite', 'Kite match invite 🪁',
    `${me.name} invited you to fly. Room code ${room.code}. Tap to join.`, `Pench:${room.code}`);
  if (!sent) {
    room.invited.delete(to);
    return fail(res, 'Could not send the invite. Try again.', 500);
  }
  res.json({ success: true });
});

// Match only: a captain picks one player from each team
router.post('/rooms/:code/bout', auth, (req, res) => {
  const room = rooms.get(req.params.code);
  if (!room || !room.match) return fail(res, 'Match sky not found.', 404);
  const me = room.players.get(req.uid);
  if (!me || !me.captain) return fail(res, 'Only a captain can choose the players.', 403);
  if (room.status === 'playing') return fail(res, 'A bout is already running.');
  const a = room.players.get(String(req.body.a)), b = room.players.get(String(req.body.b));
  if (!a || !b || a.side === b.side) return fail(res, 'Pick one player from each team.');
  [a, b].forEach((p, i) => { place(p); p.ax = i ? 0.82 : 0.18; p.x = p.tx = p.ax; });
  Object.assign(room, { bout: [a.id, b.id], status: 'playing', winner: '' });
  res.json(view(room, req.uid));
});

router.post('/rooms/:code/sync', auth, (req, res) => {
  const room = rooms.get(req.params.code);
  const p = room && room.players.get(req.uid);
  if (!p) return fail(res, 'You are no longer in this room.', 404);
  p.seen = Date.now();
  p.tx = clamp(req.body.x, 0.06, 0.94, p.tx);
  p.ty = clamp(req.body.y, 0.08, 0.72, p.ty);
  p.pull = req.body.pull === true;
  p.loose = req.body.loose === true;
  res.json(view(room, req.uid));
});

router.post('/rooms/:code/leave', auth, (req, res) => {
  const room = rooms.get(req.params.code);
  if (room) room.players.delete(req.uid);
  res.json({ success: true });
});

const anchor = (p) => [p.ax || ANCHORS[p.slot % ANCHORS.length], 0.9];
const side = (a, b, c) => (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
const crosses = (a, b, c, d) => side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0;
const damage = (from, to, dt) =>
  dt * stats(from.kite)[1] * (from.pull ? 0.35 : from.loose ? 0.18 : 0.12) * (to.loose ? 0.5 : 1);

function step(room, dt) {
  let list = [...room.players.values()];
  if (room.match) list = list.filter((p) => room.bout.includes(p.id));
  for (const p of list) {
    const k = Math.min(1, 2.2 * stats(p.kite)[0] * dt);
    p.x += (p.tx - p.x) * k;
    p.y = clamp(p.y + (p.ty - p.y) * k + (p.pull ? -0.34 : p.loose ? 0.13 : 0) * dt, 0.08, 0.72, p.y);
    if (p.pull || p.loose) p.ty = p.y;
    p.len = clamp(p.len + (p.loose ? 0.5 : p.pull ? -0.6 : 0) * dt, 0, 1, p.len);
    p.safe -= dt;
  }
  for (let i = 0; i < list.length; i++) {
    for (let j = i + 1; j < list.length; j++) {
      const a = list[i], b = list[j];
      if (a.safe > 0 || b.safe > 0 || !crosses(anchor(a), [a.x, a.y], anchor(b), [b.x, b.y])) continue;
      a.hp -= damage(b, a, dt);
      b.hp -= damage(a, b, dt);
      if (a.hp > 0 && b.hp > 0) continue;
      const [winner, loser] = a.hp > b.hp ? [a, b] : [b, a];
      winner.score++;
      loser.lost++;
      if (room.match) saveCut(room, winner, loser).catch((e) => console.error('Pench cut save error:', e));
      room.cuts = [...room.cuts, { n: (room.cuts.at(-1)?.n || 0) + 1, by: winner.id, victim: loser.id }].slice(-20);
      place(loser);
      winner.hp = 1;
      // in a match every bout ends with one cut
      if (room.match || winner.score >= WIN) Object.assign(room, { status: 'over', winner: winner.name });
      if (room.status === 'over') return;
    }
  }
}

setInterval(() => {
  const now = Date.now();
  for (const [code, room] of rooms) {
    // a waiting room stays 5 minutes, so the host can switch apps to share the code
    const limit = !room.match && room.status !== 'playing' ? 300000 : 8000;
    for (const [id, p] of room.players) if (now - p.seen > limit) room.players.delete(id);
    if (!room.players.size) { rooms.delete(code); continue; }
    if (!room.players.has(room.host)) room.host = room.players.keys().next().value;
    if (room.match) {
      if (room.status === 'playing' && !room.bout.every((id) => room.players.has(id))) room.status = 'waiting';
    } else if (room.status === 'playing' && room.players.size < 2) room.status = 'waiting';
    if (room.status === 'playing') step(room, TICK / 1000);
  }
}, TICK).unref();

module.exports = router;
