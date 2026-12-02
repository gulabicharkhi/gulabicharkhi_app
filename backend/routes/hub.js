const express = require('express');
const mongoose = require('mongoose');
const Message = require('../models/Message');
const Content = require('../models/Content');
const StreamChat = require('../models/StreamChat');
const InsuranceClaim = require('../models/InsuranceClaim');
const Tournament = require('../models/Tournament');
const Battle = require('../models/Battle');
const Team = require('../models/Team');
const User = require('../models/User');
const Notification = require('../models/Notification');
const PageContent = require('../models/PageContent');
const { DEFAULTS, ICONS } = require('../config/pageDefaults');
const { protect } = require('../middleware/authMiddleware');

// ============================================================
// Menu pages (hamburger icon): messages, community, events, seniors, vlogs,
// streaming, screenshots, insurance, tournament updates/scoring, score centre.
//
// Admin = email listed in the ADMIN_EMAILS env var (comma separated). Add it on Render.
// ============================================================

const router = express.Router();

const fail = (res, status, message, extra = {}) => res.status(status).json({ success: false, message, ...extra });
const wrap = (label, fn) => async (req, res) => {
  try { await fn(req, res); } catch (error) {
    console.error(`${label} error:`, error);
    if (!res.headersSent) fail(res, 500, 'Something went wrong. Try again.');
  }
};
const sid = (v) => String(v && v._id ? v._id : v);
const isAdmin = (u) => {
  const list = (process.env.ADMIN_EMAILS || '').split(',').map((e) => e.trim().toLowerCase()).filter(Boolean);
  return !!u && !!u.email && list.includes(String(u.email).toLowerCase());
};
// Who can add streams and go live: admins AND team captains
const canStream = async (u) => isAdmin(u) || !!(await Team.exists({ captain: u._id }));
const adminOnly = (req, res, next) => (isAdmin(req.user) ? next() : fail(res, 403, 'Only admins can do this.'));
const okUrl = (v) => !v || /^https?:\/\/\S+$/i.test(v);
const esc = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

// Who am I (frontend shows the "Add" buttons of admin-only pages)
router.get('/me', protect, wrap('Hub me', async (req, res) => {
  res.json({ success: true, isAdmin: isAdmin(req.user), canStream: await canStream(req.user), userId: sid(req.user._id) });
}));

// ==================== EDITABLE PAGES (rules, scoring, onboarding, insurance) ====================
// Text lives in MongoDB (model PageContent). Everyone can read, only admins can edit
// from inside the app - no new app build is needed for a text change.

const PAGE_KEYS = Object.keys(DEFAULTS);
const clip = (v, n) => String(v == null ? '' : v).trim().slice(0, n);
const cleanPoints = (arr, maxItems = 30) =>
  (Array.isArray(arr) ? arr : []).map((p) => clip(p, 500)).filter(Boolean).slice(0, maxItems);

// Returns the cleaned data, or a string with the validation error
function cleanPage(key, d) {
  if (!d || typeof d !== 'object') return 'Invalid content.';
  const title = clip(d.title, 80);
  const subtitle = clip(d.subtitle, 120);
  if (!title) return 'Title is required.';

  if (key === 'rules' || key === 'scoring') {
    const intro = clip(d.intro, 800);
    const sections = (Array.isArray(d.sections) ? d.sections : []).slice(0, 30).map((s) => ({
      icon: ICONS.includes(s && s.icon) ? s.icon : 'info',
      title: clip(s && s.title, 80),
      points: cleanPoints(s && s.points),
    })).filter((s) => s.title);
    if (!sections.length) return 'Add at least one section.';
    if (sections.some((s) => !s.points.length)) return 'Every section needs at least one point.';
    return { title, subtitle, intro, sections };
  }
  if (key === 'onboarding') {
    const steps = (Array.isArray(d.steps) ? d.steps : []).slice(0, 15).map((s) => ({
      emoji: clip(s && s.emoji, 8) || '🪁',
      title: clip(s && s.title, 80),
      text: clip(s && s.text, 400),
    })).filter((s) => s.title);
    if (!steps.length) return 'Add at least one step.';
    return { title, subtitle, steps };
  }
  if (key === 'insurance') {
    const points = cleanPoints(d.points, 15);
    if (!points.length) return 'Add at least one point.';
    return { title, subtitle, coverTitle: clip(d.coverTitle, 80) || 'What is covered', points };
  }
  return 'Unknown page.';
}

const pageJson = (doc, isDefault = false) => ({
  key: doc.key, data: doc.data, updatedAt: doc.updatedAt, isDefault,
});

router.get('/pages/:key', protect, wrap('Page get', async (req, res) => {
  const key = req.params.key;
  if (!PAGE_KEYS.includes(key)) return fail(res, 404, 'Page not found.');
  // First read saves the starting text into the database (race-safe upsert)
  const doc = await PageContent.findOneAndUpdate(
    { key },
    { $setOnInsert: { key, data: DEFAULTS[key], updatedAt: new Date() } },
    { upsert: true, new: true, setDefaultsOnInsert: true },
  ).lean();
  res.json({ success: true, page: pageJson(doc) });
}));

router.put('/pages/:key', protect, adminOnly, wrap('Page save', async (req, res) => {
  const key = req.params.key;
  if (!PAGE_KEYS.includes(key)) return fail(res, 404, 'Page not found.');
  const data = cleanPage(key, req.body && req.body.data);
  if (typeof data === 'string') return fail(res, 400, data);
  const doc = await PageContent.findOneAndUpdate(
    { key },
    { $set: { data, updatedBy: req.user._id, updatedAt: new Date() } },
    { upsert: true, new: true, setDefaultsOnInsert: true },
  ).lean();
  res.json({ success: true, message: 'Saved. Users will see the new text now.', page: pageJson(doc) });
}));

// Reset to the built-in starting text
router.delete('/pages/:key', protect, adminOnly, wrap('Page reset', async (req, res) => {
  const key = req.params.key;
  if (!PAGE_KEYS.includes(key)) return fail(res, 404, 'Page not found.');
  const doc = await PageContent.findOneAndUpdate(
    { key },
    { $set: { data: DEFAULTS[key], updatedBy: req.user._id, updatedAt: new Date() } },
    { upsert: true, new: true, setDefaultsOnInsert: true },
  ).lean();
  res.json({ success: true, message: 'Reset to the default text.', page: pageJson(doc, true) });
}));

// ==================== DIRECT MESSAGES ====================

router.get('/messages/unread-count', protect, wrap('DM unread', async (req, res) => {
  const count = await Message.countDocuments({ to: req.user._id, read: false });
  res.json({ success: true, count });
}));

// Conversation list: last message + unread count per person
router.get('/messages/conversations', protect, wrap('DM list', async (req, res) => {
  const me = new mongoose.Types.ObjectId(sid(req.user._id));
  const rows = await Message.aggregate([
    { $match: { $or: [{ from: me }, { to: me }] } },
    { $sort: { createdAt: -1 } },
    { $group: {
        _id: { $cond: [{ $eq: ['$from', me] }, '$to', '$from'] },
        last: { $first: '$$ROOT' },
        unread: { $sum: { $cond: [{ $and: [{ $eq: ['$to', me] }, { $eq: ['$read', false] }] }, 1, 0] } },
    } },
    { $sort: { 'last.createdAt': -1 } },
    { $limit: 50 },
  ]);
  const users = await User.find({ _id: { $in: rows.map((r) => r._id) } }).select('name photo').lean();
  const byId = Object.fromEntries(users.map((u) => [sid(u), u]));
  res.json({
    success: true,
    conversations: rows.map((r) => ({
      userId: sid(r._id),
      name: (byId[sid(r._id)] || {}).name || 'Player',
      lastText: r.last.text,
      lastAt: r.last.createdAt,
      lastFromMe: sid(r.last.from) === sid(me),
      unread: r.unread,
    })),
  });
}));

// People to start a chat with: search by name, or (no query) my teammates
router.get('/messages/people', protect, wrap('DM people', async (req, res) => {
  const q = String(req.query.q || '').trim();
  let users = [];
  if (q.length >= 2) {
    users = await User.find({ name: new RegExp(esc(q), 'i'), _id: { $ne: req.user._id } }).select('name').limit(20).lean();
  } else if (req.user.team) {
    const team = await Team.findById(sid(req.user.team)).select('members captain').lean();
    const ids = [...(team ? team.members : []), team && team.captain].filter(Boolean).map(sid).filter((i) => i !== sid(req.user._id));
    users = await User.find({ _id: { $in: ids } }).select('name').limit(30).lean();
  }
  // No search text: after my teammates, also list other players so anyone can message anyone
  if (q.length < 2) {
    const have = users.map(sid).concat(sid(req.user._id));
    const others = await User.find({ _id: { $nin: have } }).select('name').sort({ name: 1 }).limit(40).lean();
    users = users.concat(others);
  }
  res.json({ success: true, people: users.map((u) => ({ id: sid(u), name: u.name || 'Player' })) });
}));

router.get('/messages/with/:userId', protect, wrap('DM thread', async (req, res) => {
  const other = req.params.userId;
  if (!mongoose.isValidObjectId(other)) return fail(res, 400, 'Invalid user id');
  const u = await User.findById(other).select('name').lean();
  if (!u) return fail(res, 404, 'User not found.');
  const msgs = await Message.find({
    $or: [{ from: req.user._id, to: other }, { from: other, to: req.user._id }],
  }).sort({ createdAt: -1 }).limit(100).lean();
  await Message.updateMany({ from: other, to: req.user._id, read: false }, { $set: { read: true } });
  res.json({
    success: true,
    user: { id: sid(u), name: u.name || 'Player' },
    messages: msgs.reverse().map((m) => ({ id: m._id, mine: sid(m.from) === sid(req.user._id), text: m.text, createdAt: m.createdAt })),
  });
}));

router.post('/messages/with/:userId', protect, wrap('DM send', async (req, res) => {
  const other = req.params.userId;
  if (!mongoose.isValidObjectId(other)) return fail(res, 400, 'Invalid user id');
  if (sid(other) === sid(req.user._id)) return fail(res, 400, 'You cannot message yourself.');
  const text = String(req.body.text || '').trim().slice(0, 1000);
  if (!text) return fail(res, 400, 'Message cannot be empty.');
  const u = await User.findById(other).select('_id').lean();
  if (!u) return fail(res, 404, 'User not found.');
  const m = await Message.create({ from: req.user._id, to: other, text });
  await Notification.send(other, 'direct_message', `${req.user.name || 'Player'} sent you a message`, text.slice(0, 120));
  res.status(201).json({ success: true, message: { id: m._id, mine: true, text: m.text, createdAt: m.createdAt } });
}));

// ==================== CONTENT FEEDS ====================
// community + screenshot: any user can post.  event / senior / vlog / stream: admin only.

const USER_TYPES = ['community', 'screenshot'];

// ---- live viewers (kept in memory: streamId -> Map(userId -> last seen ms)) ----
// A viewer counts as "watching" if the app pinged in the last 20 seconds.
// NOTE: in-memory = fine for one server instance (Render free / single dyno).
const VIEWER_TTL = 20 * 1000;
const viewersMap = new Map();
function touchViewer(streamId, uid) {
  const key = String(streamId);
  if (!viewersMap.has(key)) viewersMap.set(key, new Map());
  viewersMap.get(key).set(String(uid), Date.now());
}
function dropViewer(streamId, uid) {
  const m = viewersMap.get(String(streamId));
  if (m) m.delete(String(uid));
}
function viewerCount(streamId) {
  const m = viewersMap.get(String(streamId));
  if (!m) return 0;
  const now = Date.now();
  for (const [u, t] of m) if (now - t > VIEWER_TTL) m.delete(u);
  if (!m.size) viewersMap.delete(String(streamId));
  return m.size;
}
const chatLast = new Map(); // `${streamId}:${uid}` -> last message time (spam guard)
const card = (c, uid) => ({
  id: c._id, type: c.type, title: c.title, body: c.body, url: c.url, imageUrl: c.imageUrl,
  place: c.place, eventDate: c.eventDate, live: !!c.live, authorName: c.authorName,
  startedAt: c.startedAt || null, endedAt: c.endedAt || null, scheduledAt: c.scheduledAt || null,
  chatEnabled: c.chatEnabled !== false, viewers: c.type === 'stream' ? viewerCount(c._id) : 0,
  refType: c.refType, refId: c.refId,
  likes: (c.likes || []).length, liked: (c.likes || []).some((l) => sid(l) === uid),
  mine: !!c.author && sid(c.author) === uid, createdAt: c.createdAt,
});

router.get('/content', protect, wrap('Content list', async (req, res) => {
  const type = String(req.query.type || '');
  if (!['community', 'screenshot', 'event', 'senior', 'vlog', 'stream'].includes(type)) return fail(res, 400, 'Invalid type');
  const q = { type, active: true };
  const sort = type === 'event' ? { eventDate: 1 } : type === 'stream' ? { live: -1, createdAt: -1 } : { createdAt: -1 };
  const items = await Content.find(q).sort(sort).limit(100).lean();
  const uid = sid(req.user._id);
  res.json({ success: true, items: items.map((c) => card(c, uid)) });
}));

router.post('/content', protect, wrap('Content create', async (req, res) => {
  const b = req.body || {};
  const type = String(b.type || '');
  if (!['community', 'screenshot', 'event', 'senior', 'vlog', 'stream'].includes(type)) return fail(res, 400, 'Invalid type');
  if (type === 'stream') {
    if (!(await canStream(req.user))) return fail(res, 403, 'Only team captains and admins can start a stream.');
  } else if (!USER_TYPES.includes(type) && !isAdmin(req.user)) return fail(res, 403, 'Only admins can add this.');
  const title = String(b.title || '').trim();
  if (!title) return fail(res, 400, 'Title is required.');
  if (!okUrl(b.url) || !okUrl(b.imageUrl)) return fail(res, 400, 'Links must start with http:// or https://');
  if (type === 'screenshot' && !b.url && !b.imageUrl) return fail(res, 400, 'Add the screenshot link.');
  if (['vlog', 'stream'].includes(type) && !b.url) return fail(res, 400, 'Add the video / stream link.');
  let eventDate = null;
  if (type === 'event') {
    eventDate = b.eventDate ? new Date(b.eventDate) : null;
    if (!eventDate || isNaN(eventDate)) return fail(res, 400, 'Event date is required.');
  }
  const c = await Content.create({
    type, title: title.slice(0, 140),
    body: String(b.body || '').trim().slice(0, 2000),
    url: String(b.url || '').trim(), imageUrl: String(b.imageUrl || '').trim(),
    place: String(b.place || '').trim().slice(0, 120), eventDate,
    live: type === 'stream' && !!b.live,
    startedAt: type === 'stream' && b.live ? new Date() : null,
    scheduledAt: type === 'stream' && b.scheduledAt && !isNaN(new Date(b.scheduledAt)) ? new Date(b.scheduledAt) : null,
    chatEnabled: b.chatEnabled === false ? false : true,
    refType: ['Battle', 'Tournament'].includes(b.refType) && mongoose.isValidObjectId(b.refId) ? b.refType : null,
    refId: ['Battle', 'Tournament'].includes(b.refType) && mongoose.isValidObjectId(b.refId) ? b.refId : null,
    author: req.user._id, authorName: req.user.name || 'Player',
  });
  if (type === 'stream' && c.live) notifyStreamLive(c).catch(() => {});
  res.status(201).json({ success: true, item: card(c, sid(req.user._id)) });
}));

router.post('/content/:id/like', protect, wrap('Content like', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid id');
  const c = await Content.findById(req.params.id);
  if (!c || !c.active) return fail(res, 404, 'Not found.');
  const uid = sid(req.user._id);
  const has = c.likes.some((l) => sid(l) === uid);
  await Content.updateOne({ _id: c._id }, has ? { $pull: { likes: req.user._id } } : { $addToSet: { likes: req.user._id } });
  res.json({ success: true, liked: !has, likes: c.likes.length + (has ? -1 : 1) });
}));

router.delete('/content/:id', protect, wrap('Content delete', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid id');
  const c = await Content.findById(req.params.id);
  if (!c) return fail(res, 404, 'Not found.');
  if (!isAdmin(req.user) && sid(c.author) !== sid(req.user._id)) return fail(res, 403, 'You can only delete your own posts.');
  await Content.deleteOne({ _id: c._id });
  if (c.type === 'stream') { StreamChat.deleteMany({ stream: c._id }).catch(() => {}); viewersMap.delete(String(c._id)); }
  res.json({ success: true });
}));

// ==================== LIVE STREAMING ====================
// Admin: go live / end live.  Everyone: watch (viewer count) + live chat.
//   POST   /streams/:id/live            (admin)  { live: true|false }
//   GET    /streams/:id/state                    one stream (status + viewers)
//   GET    /streams/:id/chat?since=ISO           new chat messages + viewers + live status (poll every ~3s)
//   POST   /streams/:id/chat                     { text }
//   DELETE /streams/:id/chat/:msgId     (admin)  remove a message
//   POST   /streams/:id/leave                    viewer left

async function notifyStreamLive(c) {
  const users = await User.find({}).select('_id').limit(5000).lean();
  await Notification.broadcast(users.map((u) => u._id), 'stream_live', '🔴 Live now', c.title, 'Content', c._id);
}

async function loadStream(req, res) {
  if (!mongoose.isValidObjectId(req.params.id)) { fail(res, 400, 'Invalid stream id'); return null; }
  const c = await Content.findById(req.params.id);
  if (!c || c.type !== 'stream' || !c.active) { fail(res, 404, 'Stream not found.'); return null; }
  return c;
}

router.post('/streams/:id/live', protect, wrap('Stream live toggle', async (req, res) => {
  const c = await loadStream(req, res);
  if (!c) return;
  if (!isAdmin(req.user) && sid(c.author) !== sid(req.user._id)) return fail(res, 403, 'Only the person who created this stream (or an admin) can start / end it.');
  const goLive = !!(req.body && req.body.live);
  if (goLive && !c.live) {
    c.live = true; c.startedAt = new Date(); c.endedAt = null; c.scheduledAt = null; c.peakViewers = 0;
    await c.save();
    notifyStreamLive(c).catch(() => {});
  } else if (!goLive && c.live) {
    c.live = false; c.endedAt = new Date();
    await c.save();
    viewersMap.delete(String(c._id));
  }
  res.json({ success: true, item: card(c, sid(req.user._id)) });
}));

router.get('/streams/:id/state', protect, wrap('Stream state', async (req, res) => {
  const c = await loadStream(req, res);
  if (!c) return;
  res.json({ success: true, item: card(c, sid(req.user._id)) });
}));

router.get('/streams/:id/chat', protect, wrap('Stream chat poll', async (req, res) => {
  const c = await loadStream(req, res);
  if (!c) return;
  if (c.live) touchViewer(c._id, req.user._id);
  const viewers = viewerCount(c._id);
  if (viewers > (c.peakViewers || 0)) await Content.updateOne({ _id: c._id }, { peakViewers: viewers });

  const q = { stream: c._id };
  const since = req.query.since ? new Date(String(req.query.since)) : null;
  let msgs;
  if (since && !isNaN(since)) {
    msgs = await StreamChat.find({ ...q, createdAt: { $gt: since } }).sort({ createdAt: 1 }).limit(100).lean();
  } else {
    msgs = (await StreamChat.find(q).sort({ createdAt: -1 }).limit(50).lean()).reverse(); // first load: last 50
  }
  const uid = sid(req.user._id);
  res.json({
    success: true,
    live: !!c.live, endedAt: c.endedAt || null, viewers, peakViewers: Math.max(c.peakViewers || 0, viewers),
    chatEnabled: c.chatEnabled !== false,
    messages: msgs.map((m) => ({ id: m._id, user: sid(m.user), userName: m.userName, isAdmin: !!m.isAdmin, mine: sid(m.user) === uid, text: m.text, createdAt: m.createdAt })),
  });
}));

router.post('/streams/:id/chat', protect, wrap('Stream chat send', async (req, res) => {
  const c = await loadStream(req, res);
  if (!c) return;
  if (c.chatEnabled === false) return fail(res, 403, 'Chat is turned off for this stream.');
  const text = String((req.body && req.body.text) || '').trim().slice(0, 300);
  if (!text) return fail(res, 400, 'Message cannot be empty.');
  const key = `${c._id}:${sid(req.user._id)}`;
  const now = Date.now();
  if (now - (chatLast.get(key) || 0) < 1000) return fail(res, 429, 'Slow down a little.');
  chatLast.set(key, now);
  if (chatLast.size > 5000) chatLast.clear();
  const m = await StreamChat.create({
    stream: c._id, user: req.user._id, userName: req.user.name || 'Player', isAdmin: isAdmin(req.user) || sid(c.author) === sid(req.user._id), text,
  });
  res.status(201).json({
    success: true,
    message: { id: m._id, user: sid(m.user), userName: m.userName, isAdmin: m.isAdmin, mine: true, text: m.text, createdAt: m.createdAt },
  });
}));

router.delete('/streams/:id/chat/:msgId', protect, wrap('Stream chat delete', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id) || !mongoose.isValidObjectId(req.params.msgId)) return fail(res, 400, 'Invalid id');
  const st = await Content.findById(req.params.id).select('author').lean();
  if (!st) return fail(res, 404, 'Stream not found.');
  if (!isAdmin(req.user) && sid(st.author) !== sid(req.user._id)) return fail(res, 403, 'Only the stream owner or an admin can remove messages.');
  await StreamChat.deleteOne({ _id: req.params.msgId, stream: req.params.id });
  res.json({ success: true });
}));

router.post('/streams/:id/leave', protect, wrap('Stream leave', async (req, res) => {
  if (mongoose.isValidObjectId(req.params.id)) dropViewer(req.params.id, req.user._id);
  res.json({ success: true });
}));

// ==================== PRODUCT INSURANCE ====================

router.post('/insurance', protect, wrap('Insurance claim', async (req, res) => {
  const b = req.body || {};
  const productName = String(b.productName || '').trim();
  const issue = String(b.issue || '').trim();
  if (!productName || !issue) return fail(res, 400, 'Product name and issue are required.');
  if (!okUrl(b.proofUrl)) return fail(res, 400, 'Proof link must start with http:// or https://');
  const c = await InsuranceClaim.create({
    user: req.user._id, productName: productName.slice(0, 120), issue: issue.slice(0, 1000),
    orderRef: String(b.orderRef || '').trim().slice(0, 60), phone: String(b.phone || '').trim().slice(0, 20),
    proofUrl: String(b.proofUrl || '').trim(),
  });
  res.status(201).json({ success: true, message: 'Claim submitted. We will contact you soon.', claimId: c._id });
}));

router.get('/insurance/mine', protect, wrap('Insurance mine', async (req, res) => {
  const list = await InsuranceClaim.find({ user: req.user._id }).sort({ createdAt: -1 }).limit(30).lean();
  res.json({
    success: true,
    claims: list.map((c) => ({ id: c._id, productName: c.productName, issue: c.issue, status: c.status, adminNote: c.adminNote, createdAt: c.createdAt })),
  });
}));

// ==================== TOURNAMENTS (updates, registration, scoring) ====================

const teamLite = (t) => (t && t._id ? { id: t._id, name: t.name, tag: t.tag || '' } : null);

router.get('/tournaments/overview', protect, wrap('Tournament overview', async (req, res) => {
  const myTeam = req.user.team ? sid(req.user.team) : null;
  const list = await Tournament.find({}).populate('association', 'name city').sort({ date: -1 }).limit(60).lean();
  res.json({
    success: true,
    hasTeam: !!myTeam,
    tournaments: list.map((t) => ({
      id: t._id, title: t.title, date: t.date, venue: t.venue || '', area: t.area || '',
      association: t.association ? t.association.name : '',
      registrationStatus: t.registrationStatus, targetScore: t.targetScore || 0,
      registeredCount: (t.registeredTeams || []).length,
      registered: !!myTeam && (t.registeredTeams || []).some((x) => sid(x) === myTeam),
      noticesCount: (t.notices || []).length, hasResults: (t.results || []).length > 0,
    })),
  });
}));

router.get('/tournaments/:id', protect, wrap('Tournament detail', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid tournament id');
  const t = await Tournament.findById(req.params.id)
    .populate('association', 'name city').populate('registeredTeams', 'name tag').populate('results.team', 'name tag').lean();
  if (!t) return fail(res, 404, 'Tournament not found.');
  const myTeam = req.user.team ? sid(req.user.team) : null;
  res.json({
    success: true,
    tournament: {
      id: t._id, title: t.title, date: t.date, venue: t.venue || '', area: t.area || '', description: t.description || '',
      association: t.association ? t.association.name : '', registrationStatus: t.registrationStatus, targetScore: t.targetScore || 0,
      registered: !!myTeam && (t.registeredTeams || []).some((x) => sid(x) === myTeam),
      teams: (t.registeredTeams || []).map(teamLite),
      notices: (t.notices || []).slice().reverse().map((n) => ({ title: n.title, body: n.body, createdAt: n.createdAt })),
      results: (t.results || []).slice().sort((a, z) => (a.rank || 999) - (z.rank || 999) || z.points - a.points)
        .map((r) => ({ team: teamLite(r.team), rank: r.rank, points: r.points, cuts: r.cuts })),
    },
  });
}));

// everyone who plays for a team (members + captain)
const teamUserIds = async (teamIds) => {
  const teams = await Team.find({ _id: { $in: teamIds } }).select('members captain').lean();
  const ids = new Set();
  teams.forEach((t) => { (t.members || []).forEach((m) => ids.add(sid(m))); if (t.captain) ids.add(sid(t.captain)); });
  return [...ids];
};

router.post('/tournaments', protect, adminOnly, wrap('Tournament create', async (req, res) => {
  const b = req.body || {};
  const title = String(b.title || '').trim();
  const date = b.date ? new Date(b.date) : null;
  if (!title || !date || isNaN(date)) return fail(res, 400, 'Title and date are required.');
  const t = await Tournament.create({
    title: title.slice(0, 100), date, venue: String(b.venue || '').slice(0, 100), area: String(b.area || '').slice(0, 100),
    description: String(b.description || '').slice(0, 1000),
    targetScore: [5, 7, 9].includes(Number(b.targetScore)) ? Number(b.targetScore) : 0,
  });
  const everyone = await User.find({}).select('_id').limit(5000).lean();
  await Notification.broadcast(everyone.map(sid), 'tournament_new', `New tournament: ${t.title} 🏆`, 'Registrations are open. Open Menu > Tournaments to register your team.', 'Tournament', t._id);
  res.status(201).json({ success: true, id: t._id });
}));

router.post('/tournaments/:id/notice', protect, adminOnly, wrap('Tournament notice', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid tournament id');
  const title = String(req.body.title || '').trim().slice(0, 120);
  const body = String(req.body.body || '').trim().slice(0, 500);
  if (!title) return fail(res, 400, 'Title is required.');
  const t = await Tournament.findById(req.params.id);
  if (!t) return fail(res, 404, 'Tournament not found.');
  t.notices.push({ title, body });
  await t.save();
  const ids = req.body.audience === 'all'
    ? (await User.find({}).select('_id').limit(5000).lean()).map(sid)
    : await teamUserIds(t.registeredTeams);
  if (ids.length) await Notification.broadcast(ids, 'tournament_notice', `${t.title}: ${title}`, body, 'Tournament', t._id);
  res.json({ success: true, notified: ids.length });
}));

// body: { results: [{ teamId, rank, points, cuts }] }
router.put('/tournaments/:id/results', protect, adminOnly, wrap('Tournament results', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid tournament id');
  const t = await Tournament.findById(req.params.id);
  if (!t) return fail(res, 404, 'Tournament not found.');
  const rows = (Array.isArray(req.body.results) ? req.body.results : [])
    .filter((r) => mongoose.isValidObjectId(r.teamId))
    .map((r) => ({ team: r.teamId, rank: Math.max(0, parseInt(r.rank, 10) || 0), points: parseInt(r.points, 10) || 0, cuts: Math.max(0, parseInt(r.cuts, 10) || 0) }));
  t.results = rows;
  await t.save();
  const ids = await teamUserIds(rows.map((r) => r.team));
  if (ids.length) await Notification.broadcast(ids, 'tournament_results', `${t.title}: results are out 🏆`, 'Open Menu > Tournaments to see the scores.', 'Tournament', t._id);
  res.json({ success: true });
}));

// ==================== SCORE CENTRE (player-wise bifurcation) ====================

// My team's matches (live + finished)
router.get('/scores/matches', protect, wrap('Score matches', async (req, res) => {
  const filter = { status: { $in: ['live', 'final'] } };
  // ?scope=all -> every live / finished match (Leaderboard > Scores); default = my team's matches
  if (req.query.scope !== 'all') {
    if (req.user.team) {
      const tid = req.user.team._id || req.user.team;
      filter.$or = [{ challengerTeam: tid }, { opponentTeam: tid }];
    } else {
      return res.json({ success: true, hasTeam: false, matches: [] });
    }
  }
  const list = await Battle.find(filter).populate('challengerTeam', 'name tag').populate('opponentTeam', 'name tag')
    .sort({ updatedAt: -1 }).limit(30).lean();
  res.json({
    success: true, hasTeam: true,
    matches: list.map((b) => ({
      id: b._id, status: b.status, targetScore: b.targetScore || 0, winner: b.winner,
      challenger: teamLite(b.challengerTeam), opponent: teamLite(b.opponentTeam),
      challengerCuts: b.challengerCuts, opponentCuts: b.opponentCuts, venue: b.venue || '',
      when: b.endedAt || b.startedAt || b.scheduledAt || b.createdAt,
    })),
  });
}));

// One match: running (continue) score + every player's cuts / lost / best streak
router.get('/scores/matches/:id', protect, wrap('Score match', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid battle id');
  const rosterPop = { select: 'name tag captain members', populate: [{ path: 'members', select: 'name' }, { path: 'captain', select: 'name' }] };
  const b = await Battle.findById(req.params.id)
    .populate({ path: 'challengerTeam', ...rosterPop }).populate({ path: 'opponentTeam', ...rosterPop })
    .populate('cutEvents.winners', 'name').populate('cutEvents.losers', 'name').lean();
  if (!b) return fail(res, 404, 'Match not found.');
  const chId = sid(b.challengerTeam);
  const events = (b.cutEvents || []).slice().sort((a, z) => new Date(a.createdAt) - new Date(z.createdAt));
  const target = b.targetScore || 0;

  const players = {};
  const touch = (u, side) => {
    const id = sid(u);
    if (!players[id]) players[id] = { id, name: u.name || 'Player', team: side, isCaptain: false, cuts: 0, lost: 0, pending: 0, streak: 0, bestStreak: 0 };
    return players[id];
  };
  // Everyone on both rosters shows up, even with 0 cuts (so "who did not cut" is visible too)
  [['challenger', b.challengerTeam], ['opponent', b.opponentTeam]].forEach(([side, t]) => {
    if (!t || typeof t !== 'object') return;
    if (t.captain && t.captain._id) touch(t.captain, side).isCaptain = true;
    (t.members || []).forEach((u) => { if (u && u._id) touch(u, side); });
  });
  let ch = 0, op = 0;
  const timeline = [];
  for (const c of events) {
    const winSide = sid(c.claimedByTeam) === chId ? 'challenger' : 'opponent';
    const loseSide = winSide === 'challenger' ? 'opponent' : 'challenger';
    const winners = c.winners || [], losers = c.losers || [];
    if (c.status === 'pending') {
      winners.forEach((u) => { touch(u, winSide).pending += 1; });
      continue;
    }
    if (c.status !== 'approved') continue;
    winners.forEach((u) => { const p = touch(u, winSide); p.cuts += 1; p.streak += 1; p.bestStreak = Math.max(p.bestStreak, p.streak); });
    losers.forEach((u) => { const p = touch(u, loseSide); p.lost += 1; p.streak = 0; });
    if (winSide === 'challenger') ch += 1; else op += 1;
    timeline.push({
      n: timeline.length + 1, winnerSide: winSide,
      winners: winners.map((u) => u.name || 'Player'), losers: losers.map((u) => u.name || 'Player'),
      challengerCuts: ch, opponentCuts: op,
    });
  }
  const list = Object.values(players).sort((a, z) => z.cuts - a.cuts || a.lost - z.lost || a.name.localeCompare(z.name));
  res.json({
    success: true,
    match: {
      id: b._id, status: b.status, targetScore: target, winner: b.winner, venue: b.venue || '',
      challenger: teamLite(b.challengerTeam), opponent: teamLite(b.opponentTeam),
      challengerCuts: b.challengerCuts, opponentCuts: b.opponentCuts,
      targetReached: !!target && (b.challengerCuts >= target || b.opponentCuts >= target),
    },
    players: list.map((p) => ({
      ...p,
      bouts: p.cuts + p.lost,
      played: p.cuts + p.lost > 0,
      tiers: { five: p.bestStreak >= 5, seven: p.bestStreak >= 7, nine: p.bestStreak >= 9 },
    })),
    timeline,
  });
}));

module.exports = router;
