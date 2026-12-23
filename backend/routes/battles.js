const express = require('express');
const mongoose = require('mongoose');
const Battle = require('../models/Battle');
const Team = require('../models/Team');
const User = require('../models/User');
const Notification = require('../models/Notification');
const MatchChat = require('../models/MatchChat');
const { protect } = require('../middleware/authMiddleware');

const router = express.Router();

// ==================== Helpers ====================

const fail = (res, status, message, extra = {}) =>
  res.status(status).json({ success: false, message, ...extra });

const wrap = (label, fn) => async (req, res) => {
  try {
    await fn(req, res);
  } catch (error) {
    console.error(`${label} error:`, error);
    if (!res.headersSent) fail(res, 500, 'Something went wrong. Try again.');
  }
};

const sid = (v) => String(v && v._id ? v._id : v);

// Minimum number of players required in each team to start a match.
// Currently 1 for testing. Once every team has 5 people, set MIN_PLAYERS_TO_START=5 in the Render env.
const MIN_PLAYERS = Math.max(1, parseInt(process.env.MIN_PLAYERS_TO_START || '1', 10) || 1);

const person = (u) => ({ id: sid(u), name: u && u.name ? u.name : '' });

// ---------------------------------------------------------------------------
// User.team is the SINGLE source of truth for "which team does this person play for".
// Team.members can be stale / duplicated (a person listed in both teams), which used to make
// both logins resolve to the SAME side -> no Approve/Reject for the other team, same screen for both.
// loadTeamOf() stores { userId: teamId } in battle.$locals.teamOf; homeSide() reads it.
// ---------------------------------------------------------------------------
const loadTeamOf = async (b, extraIds = []) => {
  const ids = new Set(extraIds.map(sid));
  [b.challengerTeam, b.opponentTeam].forEach((t) => {
    if (!t) return;
    (t.members || []).forEach((m) => ids.add(sid(m)));
    if (t.captain) ids.add(sid(t.captain));
  });
  [b.challengerCaptain, b.opponentCaptain].forEach((c) => { if (c) ids.add(sid(c)); });
  const teamIds = [sid(b.challengerTeam), sid(b.opponentTeam)].filter((i) => mongoose.isValidObjectId(i));
  const idList = [...ids].filter((i) => mongoose.isValidObjectId(i));
  const users = await User.find({ $or: [{ _id: { $in: idList } }, { team: { $in: teamIds } }] })
    .select('team').lean();
  const map = {};
  users.forEach((u) => { map[String(u._id)] = u.team ? String(u.team) : null; });
  b.$locals = b.$locals || {};
  b.$locals.teamOf = map;
  return map;
};

// 'challenger' | 'opponent' = the person's own team (User.team) is this side of the battle
// 'other' = he belongs to some different team now | null = unknown (fall back to the old logic)
const homeSide = (b, id) => {
  const tm = b.$locals && b.$locals.teamOf;
  const home = tm && tm[id];
  if (!home) return null;
  if (home === sid(b.challengerTeam)) return 'challenger';
  if (home === sid(b.opponentTeam))   return 'opponent';
  return 'other';
};

// A player listed in BOTH teams (bad/seeded data) must play for ONE side only.
// Explicit captain roles decide; otherwise the challenger side keeps him.
const sharedOwner = (b, id) => {
  const hs = homeSide(b, id);
  if (hs === 'challenger' || hs === 'opponent') return hs; // his own team decides
  if (hs === 'other') return 'none';                       // belongs to another team -> plays for neither
  const inT = (t) => !!t && ((t.members || []).some((m) => sid(m) === id) || (t.captain && sid(t.captain) === id));
  if (!(inT(b.challengerTeam) && inT(b.opponentTeam))) return null; // not shared
  if (b.challengerCaptain && sid(b.challengerCaptain) === id) return 'challenger';
  if (b.opponentCaptain && sid(b.opponentCaptain) === id) return 'opponent';
  if (b.opponentTeam && b.opponentTeam.captain && sid(b.opponentTeam.captain) === id) return 'opponent';
  return 'challenger';
};

// Team members (only when populated, with names)
const rosterOf = (t) => {
  const list = ((t && t.members) || [])
    .filter((m) => m && typeof m === 'object' && m.name)
    .map((m) => ({ id: m._id, name: m.name, isCaptain: !!(t.captain && sid(t.captain) === sid(m)) }));
  // The captain always plays too - add him even if he is missing from the members array
  const cap = t && t.captain;
  if (cap && typeof cap === 'object' && cap.name && !list.some((p) => sid(p.id) === sid(cap))) {
    list.unshift({ id: cap._id, name: cap.name, isCaptain: true });
  }
  return list;
};

// W-L of every player from approved bouts (live player board)
const playerBoardOf = (b) => {
  const board = {};
  const touch = (u, team) => {
    const k = sid(u);
    if (!board[k]) {
      board[k] = {
        id: k, name: (u && u.name) || '', team, wins: 0, losses: 0, pending: 0,
        // claims this player sent himself (a captain's claim for someone else also counts for the captain)
        claims: 0, claimsApproved: 0, claimsRejected: 0, claimsPending: 0,
      };
    }
    return board[k];
  };
  // Every player on the rosters shows up on the board, even with 0W-0L
  [['challenger', b.challengerTeam], ['opponent', b.opponentTeam]].forEach(([side, t]) => {
    ((t && t.members) || [])
      .filter((m) => m && typeof m === 'object' && m.name)
      .filter((m) => { const o = sharedOwner(b, sid(m)); return !o || o === side; })
      .forEach((m) => {
        touch(m, side).isCaptain = !!(t.captain && sid(t.captain) === sid(m));
      });
    // captain missing from the members array: still show him on the board
    const cap = t && t.captain;
    if (cap && typeof cap === 'object' && cap.name) {
      const o = sharedOwner(b, sid(cap));
      if (!o || o === side) touch(cap, side).isCaptain = true;
    }
  });
  for (const c of b.cutEvents || []) {
    // claim counters for whoever sent the claim (rejected ones too)
    if (c.claimedBy) {
      const cb = board[sid(c.claimedBy)];
      if (cb) {
        cb.claims += 1;
        if (c.status === 'approved') cb.claimsApproved += 1;
        else if (c.status === 'rejected') cb.claimsRejected += 1;
        else cb.claimsPending += 1;
      }
    }
    if (c.status === 'rejected') continue;
    const winTeam  = sid(c.claimedByTeam) === sid(b.challengerTeam) ? 'challenger' : 'opponent';
    const loseTeam = winTeam === 'challenger' ? 'opponent' : 'challenger';
    // Pending claims are shown as "waiting" next to the player; only approved ones change W-L
    const isPending = c.status !== 'approved';
    (c.winners || []).forEach((u) => { const r = touch(u, winTeam);  if (isPending) r.pending += 1; else r.wins += 1; });
    (c.losers  || []).forEach((u) => { const r = touch(u, loseTeam); if (isPending) r.pending += 1; else r.losses += 1; });
  }
  return Object.values(board).sort((a, z) => z.wins - a.wins || a.losses - z.losses);
};

// A team can be deleted (disbanded) while its old battles remain -> populate gives null.
// Never crash on that: show a placeholder instead.
const teamBrief = (t) => ({
  id:   (t && t._id) || t || null,
  name: (t && t.name) || 'Deleted team',
  tag:  (t && t.tag)  || '',
  logo: (t && t.logo) || null,
  // Teams have no logo upload, so the CAPTAIN's profile photo is the team picture
  // (only present when the captain was populated with profilePhoto)
  photo: (t && t.captain && typeof t.captain === 'object' && t.captain.profilePhoto) || null,
});
// Battles whose team no longer exists are hidden from lists
const bothTeams = (b) => !!(b && b.challengerTeam && b.opponentTeam);

// Battle summary object (for the list card)
const battleCard = (b, myTeamId) => {
  const myTeam = sid(b.challengerTeam) === sid(myTeamId) ? 'challenger' : 'opponent';
  return {
    id: b._id,
    status: b.status,
    venue: b.venue || '',
    area: b.area || '',
    challengerTeam: teamBrief(b.challengerTeam),
    opponentTeam:   teamBrief(b.opponentTeam),
    challengerCuts: b.challengerCuts,
    opponentCuts:   b.opponentCuts,
    targetScore:    b.targetScore || 0,
    targetReached:  !!b.targetScore && (b.challengerCuts >= b.targetScore || b.opponentCuts >= b.targetScore),
    winner: b.winner,
    myRole: myTeam,
    challengedAt: b.challengedAt,
    startedAt:    b.startedAt,
    endedAt:      b.endedAt,
    scheduledAt:  b.scheduledAt || null,
    // Convenience: best time to display (scheduled > ended > started > challenged)
    when: b.scheduledAt || b.endedAt || b.startedAt || b.challengedAt,
  };
};

// Battle detailed object (for the Battle screen)
const battleDetail = (b, userId) => {
  const uid = sid(userId);
  const challTeam = b.challengerTeam || {};
  const oppTeam   = b.opponentTeam   || {};
  // Captain role: only captains can perform battle actions (accept/ready/cut/end).
  // opponentCaptain is set after accepting; until then the captain of the opponent team is the opponent.
  // Side first (User.team decides), then captain role ONLY on my own side.
  const mySide = sideOf(b, userId);
  const isCapOf = (side) => {
    const team  = side === 'challenger' ? challTeam : oppTeam;
    const field = side === 'challenger' ? b.challengerCaptain : b.opponentCaptain;
    return !!((field && sid(field) === uid) || (team && team.captain && sid(team.captain) === uid));
  };
  const myCaptainRole = mySide && isCapOf(mySide) ? mySide : null;
  const isChallenger = myCaptainRole === 'challenger';
  const myRole = myCaptainRole || 'viewer';
  // Player role: captain | player | viewer (players of either team take part in the match)
  const myPlayerRole = myCaptainRole ? 'captain' : mySide ? 'player' : 'viewer';

  // Can I approve/reject this cut? -> opposing captain OR the defeated player
  const canRespondTo = (c) => {
    if (b.status !== 'live' || c.status !== 'pending' || !mySide) return false;
    const claimerSide = sid(c.claimedByTeam) === sid(b.challengerTeam) ? 'challenger' : 'opponent';
    return mySide !== claimerSide; // any captain / player of the OTHER team can approve or reject
  };
  return {
    ...battleCard(b, isChallenger ? b.challengerTeam : b.opponentTeam),
    myRole,
    myCaptainRole,
    mySide,
    myPlayerRole,
    myUserId: uid,
    canClaim: b.status === 'live' && !!mySide,
    canAccept: b.status === 'pending' && myCaptainRole === 'opponent',
    canCancel: ['pending', 'accepted'].includes(b.status) && !!myCaptainRole,
    iAmReady:  myCaptainRole === 'challenger' ? !!b.challengerReady : myCaptainRole === 'opponent' ? !!b.opponentReady : false,
    challengerCaptain: b.challengerCaptain,
    opponentCaptain:   b.opponentCaptain,
    challengerReady:   b.challengerReady,
    opponentReady:     b.opponentReady,
    cutEvents: (b.cutEvents || []).map((c) => ({
      id: c._id,
      claimedBy:     c.claimedBy,
      claimedByTeam: c.claimedByTeam,
      claimedByRole: c.claimedByRole || 'captain',
      canRespond:    canRespondTo(c),
      cutPlayer:     c.cutPlayer || null,
      winners:       (c.winners || []).map(person),
      losers:        (c.losers  || []).map(person),
      status:        c.status,
      rejectionReason: c.rejectionReason || '',
      createdAt:     c.createdAt,
      resolvedAt:    c.resolvedAt || null,
    })),
    rosters: {
      challenger: rosterOf(challTeam).filter((p) => { const o = sharedOwner(b, sid(p.id)); return !o || o === 'challenger'; }),
      opponent:   rosterOf(oppTeam).filter((p) => { const o = sharedOwner(b, sid(p.id)); return !o || o === 'opponent'; }),
    },
    playerBoard: playerBoardOf(b),
    minPlayers: MIN_PLAYERS,
    startedAt:    b.startedAt,
    endedAt:      b.endedAt,
    challengedAt: b.challengedAt,
    acceptedAt:   b.acceptedAt,
  };
};

// Which side is this user on (captain OR a normal player)? null = viewer.
// Teams can be populated (captain/members) or plain ids.
const sideOf = (b, userId) => {
  const uid = sid(userId);
  // 0) The user's own team (User.team) is the truth - it can never put him on both sides
  const hs = homeSide(b, uid);
  if (hs === 'challenger' || hs === 'opponent') return hs;
  if (hs === 'other') {
    if (b.challengerCaptain && sid(b.challengerCaptain) === uid) return 'challenger';
    if (b.opponentCaptain && sid(b.opponentCaptain) === uid) return 'opponent';
    return null;
  }
  const isMember = (t) => !!t && (t.members || []).some((m) => sid(m) === uid);
  const isCap = (t) => !!t && !!t.captain && sid(t.captain) === uid;
  // 1) Captain roles are explicit and win over plain membership
  if (b.challengerCaptain && sid(b.challengerCaptain) === uid) return 'challenger';
  if (b.opponentCaptain && sid(b.opponentCaptain) === uid) return 'opponent';
  if (isCap(b.challengerTeam)) return 'challenger';
  if (isCap(b.opponentTeam)) return 'opponent';
  // 2) Normal player: member of exactly one side
  const inCh = isMember(b.challengerTeam);
  const inOp = isMember(b.opponentTeam);
  if (inCh && !inOp) return 'challenger';
  if (inOp && !inCh) return 'opponent';
  if (inCh && inOp) return 'challenger';
  return null;
};

// Is the user the captain of their team?
const isCaptainOfTeam = (team, userId) => sid(team.captain) === sid(userId);

// Is the user a participant of this battle (from the captain side)?
const getBattleRole = (battle, userId) => {
  const uid = sid(userId);
  if (sid(battle.challengerCaptain) === uid) return 'challenger';
  if (sid(battle.opponentCaptain) === uid) return 'opponent';
  return null;
};

// ==================== @POST /api/battles/challenge ====================
// A captain challenges a team to a battle
// body: { opponentTeamId, venue?, area?, lat?, lng? }
router.post('/challenge', protect, wrap('Challenge', async (req, res) => {
  const { opponentTeamId, venue, area, lat, lng, scheduledAt } = req.body;
  const targetScore = [5, 7, 9].includes(Number(req.body.targetScore)) ? Number(req.body.targetScore) : 0;

  if (!opponentTeamId || !mongoose.isValidObjectId(opponentTeamId)) {
    return fail(res, 400, 'Invalid opponent team id');
  }

  // Find my team
  const me = await User.findById(req.user._id).select('team');
  if (!me.team) return fail(res, 400, 'You must be in a team to challenge.');

  const myTeam = await Team.findById(me.team).select('captain name tag logo region city');
  if (!myTeam) return fail(res, 404, 'Your team not found.');
  if (!isCaptainOfTeam(myTeam, req.user._id)) {
    return fail(res, 403, 'Only the captain can send a challenge.');
  }

  if (sid(myTeam._id) === sid(opponentTeamId)) {
    return fail(res, 400, 'You cannot challenge your own team.');
  }

  const opponentTeam = await Team.findById(opponentTeamId).select('captain name tag logo members');
  if (!opponentTeam) return fail(res, 404, 'Opponent team not found.');

  // Is there already an existing pending/accepted/live challenge?
  const existing = await Battle.findOne({
    $or: [
      { challengerTeam: myTeam._id, opponentTeam: opponentTeamId, status: { $in: ['pending', 'accepted', 'live'] } },
      { challengerTeam: opponentTeamId, opponentTeam: myTeam._id, status: { $in: ['pending', 'accepted', 'live'] } },
    ],
  });
  if (existing) {
    return fail(res, 409, 'A challenge between these teams is already active.');
  }

  const coords = (lat && lng) ? [parseFloat(lng), parseFloat(lat)] : [0, 0];

  const battle = await Battle.create({
    challengerTeam:    myTeam._id,
    opponentTeam:      opponentTeamId,
    challengerCaptain: req.user._id,
    venue: (venue || '').trim().slice(0, 100),
    // If no area is given, use the team's city/region so the match shows up in "Near me"
    area:  ((area || '').trim() || myTeam.region || myTeam.city || '').slice(0, 100),
    location: { type: 'Point', coordinates: coords },
    scheduledAt: scheduledAt ? new Date(scheduledAt) : null,
    targetScore,
  });

  // Notification to the opponent captain
  await Notification.send(
    opponentTeam.captain,
    'battle_challenge',
    `${myTeam.name} challenged you! 🪁`,
    `${myTeam.name} has sent you a kite battle challenge.` +
      (battle.venue ? ` Venue: ${battle.venue}.` : '') +
      (battle.scheduledAt
        ? ` Time: ${new Date(battle.scheduledAt).toLocaleString('en-IN', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'Asia/Kolkata' })}.`
        : '') +
      (targetScore ? ` Format: first to ${targetScore} cuts.` : '') +
      ' Accept or decline.',
    'Battle',
    battle._id
  );

  res.status(201).json({
    success: true,
    message: `Challenge sent to ${opponentTeam.name}!`,
    battle: battleDetail(battle, req.user._id),
  });
}));

// ==================== @GET /api/battles/arena ====================
// Battle Arena screen - incoming challenges, outgoing challenges, ready opponents
// Only the captain can view this
router.get('/arena', protect, wrap('Arena', async (req, res) => {
  const me = await User.findById(req.user._id).select('team');
  if (!me.team) {
    return res.status(200).json({ success: true, hasTeam: false, incoming: [], outgoing: [], active: [], readyOpponents: [] });
  }

  const myTeam = await Team.findById(me.team).select('captain name tag logo');
  if (!myTeam) {
    return res.status(200).json({ success: true, hasTeam: false, incoming: [], outgoing: [], active: [], readyOpponents: [] });
  }
  const isCaptain = isCaptainOfTeam(myTeam, req.user._id);
  const uid = sid(req.user._id);

  // Active = accepted (waiting to start) or live battles that include my team.
  // EVERY member of the team sees these (captain AND players) so players can open the live match.
  const active = await Battle.find({
    $or: [{ challengerTeam: myTeam._id }, { opponentTeam: myTeam._id }],
    status: { $in: ['accepted', 'live'] },
  }).populate('challengerTeam', 'name tag logo')
    .populate('opponentTeam',   'name tag logo')
    .sort({ updatedAt: -1 })
    .limit(20);

  // How many pending cut claims are waiting for MY approval in each battle
  // (claim made by the other team, and I am the captain or one of the defeated players)
  const activeCards = active.filter(bothTeams).map((b) => {
    const card = battleCard(b, myTeam._id);
    const pendingForMe = b.status !== 'live' ? 0 : (b.cutEvents || []).filter((c) => {
      if (c.status !== 'pending') return false;
      if (sid(c.claimedByTeam) === sid(myTeam._id)) return false;   // our own claim
      return true; // every member of the other team can respond
    }).length;
    return { ...card, pendingForMe, amCaptain: isCaptain };
  });

  // Non-captain: no challenge actions, but they still see their team's matches
  if (!isCaptain) {
    return res.status(200).json({
      success: true, hasTeam: true, isCaptain: false,
      myTeam: { id: myTeam._id, name: myTeam.name, tag: myTeam.tag },
      incoming: [], outgoing: [], active: activeCards, readyOpponents: [],
    });
  }

  // Incoming = pending challenges where my team is opponent
  const incoming = await Battle.find({
    opponentTeam: myTeam._id,
    status: 'pending',
  }).populate('challengerTeam', 'name tag logo region members maxMembers')
    .populate('opponentTeam',   'name tag logo')
    .sort({ challengedAt: -1 });

  // Outgoing = pending challenges where my team is challenger
  const outgoing = await Battle.find({
    challengerTeam: myTeam._id,
    status: 'pending',
  }).populate('challengerTeam', 'name tag logo')
    .populate('opponentTeam',   'name tag logo region members maxMembers')
    .sort({ challengedAt: -1 });

  // Ready opponents = other public teams (excluding mine, excluding already challenged)
  const activeBattleTeamIds = [...incoming, ...outgoing].flatMap((b) => [
    sid(b.challengerTeam), sid(b.opponentTeam),
  ]);
  const readyOpponents = await Team.find({
    _id: { $ne: myTeam._id, $nin: activeBattleTeamIds },
    isPublic: true,
  }).select('name tag logo region city members maxMembers captain').limit(50);

  res.status(200).json({
    success: true,
    hasTeam: true,
    isCaptain: true,
    myTeam: { id: myTeam._id, name: myTeam.name, tag: myTeam.tag },
    incoming: incoming.filter(bothTeams).map((b) => battleCard(b, myTeam._id)),
    outgoing: outgoing.filter(bothTeams).map((b) => battleCard(b, myTeam._id)),
    active:   activeCards,
    readyOpponents: readyOpponents.map((t) => {
      // Roster = members + captain (captain always plays, even if not in members)
      const memberSet = new Set((t.members || []).map((m) => sid(m)));
      if (t.captain) memberSet.add(sid(t.captain));
      return {
        id: t._id,
        name: t.name,
        tag:  t.tag  || '',
        logo: t.logo || null,
        region: t.region || t.city || '',
        memberCount: memberSet.size,
        maxMembers:  t.maxMembers || 10,
        status: 'ready',
      };
    }),
  });
}));

// ==================== @GET /api/battles/my ====================
// All battles of my team (team page > Matches tab)
router.get('/my', protect, wrap('My battles', async (req, res) => {
  const me = await User.findById(req.user._id).select('team');
  if (!me.team) return res.status(200).json({ success: true, battles: [] });

  const q = String(req.query.status || '').trim();
  const filter = {
    $or: [{ challengerTeam: me.team }, { opponentTeam: me.team }],
  };
  if (q && ['pending','accepted','live','final','cancelled'].includes(q)) filter.status = q;

  const battles = await Battle.find(filter)
    .populate('challengerTeam', 'name tag logo')
    .populate('opponentTeam',   'name tag logo')
    .sort({ createdAt: -1 })
    .limit(50);

  res.status(200).json({
    success: true,
    battles: battles.filter(bothTeams).map((b) => battleCard(b, me.team)),
  });
}));

// ==================== @GET /api/battles/nearby ====================
// Home "Matches near you" + Matches tab.
// ?city=Jaipur   -> city appears in area/venue (when there is no GPS)
// ?lat=&lng=&radius=25000  -> by GPS (optional, distanceKm is also returned)
// ?status=live|upcoming|final|all  ?q=search  ?page=1&limit=20
// The response also includes counts {live, upcoming} (for the same city/q filter).
const escapeRe = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const toRad = (d) => (d * Math.PI) / 180;
const haversineKm = (lat1, lng1, lat2, lng2) => {
  const a =
    Math.sin(toRad(lat2 - lat1) / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(toRad(lng2 - lng1) / 2) ** 2;
  return 6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
};

router.get('/nearby', protect, wrap('Nearby battles', async (req, res) => {
  const lat    = parseFloat(req.query.lat);
  const lng    = parseFloat(req.query.lng);
  const hasGeo = Number.isFinite(lat) && Number.isFinite(lng);
  const radius = Math.min(50000, Math.max(1000, parseFloat(req.query.radius) || 25000)); // meters
  const status = String(req.query.status || 'all').trim();
  const page   = Math.max(1, parseInt(req.query.page, 10) || 1);
  const limit  = Math.min(30, Math.max(1, parseInt(req.query.limit, 10) || 20));
  const q      = String(req.query.q || '').trim().slice(0, 50);
  const city   = String(req.query.city || '').split(',')[0].trim().slice(0, 50);

  // Common filters (except status) - the counts also use these
  const and = [];
  if (city) {
    const re = new RegExp(escapeRe(city), 'i');
    // The city is in the match area/venue, or the region/city of either team is the same
    const cityTeamIds = (await Team.find({ $or: [{ region: re }, { city: re }] }).select('_id').limit(500).lean()).map((t) => t._id);
    const cityOr = [{ area: re }, { venue: re }, { challengerTeam: { $in: cityTeamIds } }, { opponentTeam: { $in: cityTeamIds } }];
    // My own team's matches are ALWAYS shown, even if the match is in another city
    // (e.g. my city is Ajmer but the match is in Jaipur)
    if (req.user.team) cityOr.push({ challengerTeam: sid(req.user.team) }, { opponentTeam: sid(req.user.team) });
    and.push({ $or: cityOr });
  }
  if (q) {
    const re = new RegExp(escapeRe(q), 'i');
    const ids = (await Team.find({ $or: [{ name: re }, { tag: re }] }).select('_id').limit(50).lean()).map((t) => t._id);
    and.push({ $or: [{ venue: re }, { area: re }, { challengerTeam: { $in: ids } }, { opponentTeam: { $in: ids } }] });
  }
  if (hasGeo) {
    // $near throws an error in countDocuments, hence $geoWithin
    and.push({ location: { $geoWithin: { $centerSphere: [[lng, lat], radius / 6378100] } } });
  }
  const base = and.length ? { $and: and } : {};

  let statusFilter;
  if (status === 'live')          statusFilter = 'live';
  else if (status === 'upcoming') statusFilter = { $in: ['pending', 'accepted'] };
  else if (status === 'final')    statusFilter = 'final';
  else                            statusFilter = { $in: ['live', 'pending', 'accepted', 'final'] };
  const filter = { ...base, status: statusFilter };

  const [battles, total, live, upcoming] = await Promise.all([
    Battle.find(filter)
      .populate('challengerTeam', 'name tag logo')
      .populate('opponentTeam',   'name tag logo')
      .sort({ challengedAt: -1 })
      .skip((page - 1) * limit)
      .limit(limit),
    Battle.countDocuments(filter),
    Battle.countDocuments({ ...base, status: 'live' }),
    Battle.countDocuments({ ...base, status: { $in: ['pending', 'accepted'] } }),
  ]);

  const myTeamId = req.user.team || null;
  const rank = { live: 0, accepted: 1, pending: 2, final: 3 };

  const cards = battles
    .filter(bothTeams)
    .map((b) => {
      const c = b.location?.coordinates || [0, 0];
      const hasLoc = !(c[0] === 0 && c[1] === 0);
      return {
        ...battleCard(b, myTeamId),
        distanceKm: hasGeo && hasLoc ? Math.round(haversineKm(lat, lng, c[1], c[0]) * 10) / 10 : null,
      };
    })
    // Live first, then upcoming, then final (within the page)
    .sort((x, y) => (rank[x.status] ?? 9) - (rank[y.status] ?? 9));

  res.status(200).json({
    success: true,
    page,
    total,
    hasMore: page * limit < total,
    counts: { live, upcoming },
    battles: cards,
  });
}));

// ==================== @GET /api/battles/:id ====================
router.get('/:id', protect, wrap('Battle detail', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid battle id');

  // ?lite=1 (live auto-refresh) skips the captain photos - the app already has them from the first load
  const capSel = req.query.lite === '1' ? 'name' : 'name profilePhoto';
  const battle = await Battle.findById(req.params.id)
    .populate({ path: 'challengerTeam', select: 'name tag logo captain members', populate: [{ path: 'members', select: 'name' }, { path: 'captain', select: capSel }] })
    .populate({ path: 'opponentTeam',   select: 'name tag logo captain members', populate: [{ path: 'members', select: 'name' }, { path: 'captain', select: capSel }] })
    .populate('challengerCaptain', 'name')
    .populate('opponentCaptain',   'name')
    .populate('cutEvents.claimedBy', 'name')
    .populate('cutEvents.cutPlayer', 'name')
    .populate('cutEvents.winners', 'name')
    .populate('cutEvents.losers', 'name');

  if (!battle) return fail(res, 404, 'Battle not found.');
  await loadTeamOf(battle, [req.user._id]);

  res.status(200).json({ success: true, battle: battleDetail(battle, req.user._id) });
}));

// ==================== @POST /api/battles/:id/accept ====================
// The opponent captain accepts the challenge
router.post('/:id/accept', protect, wrap('Accept challenge', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid battle id');

  const battle = await Battle.findById(req.params.id)
    .populate('opponentTeam', 'captain name members')
    .populate('challengerTeam', 'captain name members');

  if (!battle) return fail(res, 404, 'Battle not found.');
  if (battle.status !== 'pending') return fail(res, 400, 'This challenge is no longer pending.');

  const myTeam = battle.opponentTeam;
  if (!myTeam || !isCaptainOfTeam(myTeam, req.user._id)) {
    return fail(res, 403, 'Only the opponent captain can accept this challenge.');
  }

  battle.opponentCaptain = req.user._id;
  battle.status = 'accepted';
  battle.acceptedAt = new Date();

  // Accepting starts the match. A match scheduled for later, or a team that is short of players,
  // stays "accepted" and uses the two "Start Battle" buttons as before.
  const teams = [battle.challengerTeam, battle.opponentTeam];
  const enough = teams.every((t) => t && new Set([...(t.members || []), t.captain].filter(Boolean).map(sid)).size >= MIN_PLAYERS);
  const later = !!battle.scheduledAt && new Date(battle.scheduledAt).getTime() > Date.now() + 5 * 60 * 1000;
  const startNow = enough && !later;
  if (startNow) {
    Object.assign(battle, { status: 'live', startedAt: new Date(), challengerReady: true, opponentReady: true });
  }
  await battle.save();

  if (startNow) {
    const ids = [...new Set(teams.flatMap((t) => [...(t.members || []), t.captain]).filter(Boolean).map(sid))];
    await Notification.broadcast(
      ids,
      'battle_started',
      'Battle is LIVE! 🪁',
      `${battle.challengerTeam.name} vs ${battle.opponentTeam.name} has started!`,
      'Battle',
      battle._id
    );
  }

  // Notification to the challenger captain - include the schedule info too
  const schedText = battle.scheduledAt
    ? ` Match schedule: ${new Date(battle.scheduledAt).toLocaleString('en-IN', { dateStyle: 'medium', timeStyle: 'short' })}.`
    : '';
  if (!startNow) await Notification.send(
    battle.challengerCaptain,
    'battle_accepted',
    `${myTeam.name} accepted the challenge! 🎉`,
    `Both captains now need to press "Start Battle" and the match will go LIVE.${schedText}`,
    'Battle',
    battle._id
  );

  res.status(200).json({
    success: true,
    message: startNow
      ? 'Challenge accepted! The match is LIVE.'
      : 'Challenge accepted! The match will begin once both captains press "Start Battle".',
    battle: battleDetail(battle, req.user._id),
  });
}));

// ==================== @POST /api/battles/:id/reject ====================
// The opponent captain rejects the challenge (while pending)
// A notification goes to the challenger captain
router.post('/:id/reject', protect, wrap('Reject challenge', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid battle id');

  const battle = await Battle.findById(req.params.id)
    .populate('challengerTeam', 'captain name')
    .populate('opponentTeam',   'captain name');
  if (!battle) return fail(res, 404, 'Battle not found.');
  if (battle.status !== 'pending') {
    return fail(res, 400, 'Only pending challenges can be rejected.');
  }

  const uid = sid(req.user._id);
  // Only the captain of the opponent team can reject
  const isOppCaptain = isCaptainOfTeam(battle.opponentTeam, uid);
  if (!isOppCaptain) {
    return fail(res, 403, 'Only the opponent captain can reject this challenge.');
  }

  const { reason = '' } = req.body;
  battle.status = 'cancelled';
  battle.opponentCaptain = req.user._id; // record who rejected
  await battle.save();

  // Rejection notification to the challenger captain
  const oppName = battle.opponentTeam.name || 'Opponent';
  const reasonText = reason.trim() ? ` Reason: ${reason.trim()}` : '';
  await Notification.send(
    battle.challengerCaptain,
    'battle_rejected',
    `${oppName} rejected your challenge`,
    `${oppName} declined your battle challenge.${reasonText}`,
    'Battle',
    battle._id
  );

  res.status(200).json({
    success: true,
    message: `Challenge rejected. ${battle.challengerTeam.name} has been notified.`,
  });
}));

// ==================== @POST /api/battles/:id/cancel ====================
// Cancel a pending/accepted challenge (challenger or opponent captain)
// Note: For opponent "Decline" use /reject. Cancel = withdrawing from your own side.
router.post('/:id/cancel', protect, wrap('Cancel battle', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid battle id');

  const battle = await Battle.findById(req.params.id)
    .populate('challengerTeam', 'captain name')
    .populate('opponentTeam',   'captain name');
  if (!battle) return fail(res, 404, 'Battle not found.');

  const uid = sid(req.user._id);
  const isChallCaptain = sid(battle.challengerCaptain) === uid;
  const isOppCaptain   = sid(battle.opponentCaptain)   === uid;

  if (!isChallCaptain && !isOppCaptain) {
    return fail(res, 403, 'Only a captain involved in this battle can cancel it.');
  }
  if (!['pending', 'accepted'].includes(battle.status)) {
    return fail(res, 400, 'Only pending or accepted battles can be cancelled.');
  }

  battle.status = 'cancelled';
  await battle.save();

  // Cancel notification to the other side
  const myName = isChallCaptain
    ? (battle.challengerTeam.name || 'Challenger')
    : (battle.opponentTeam.name   || 'Opponent');
  const notifyUser = isChallCaptain ? battle.opponentCaptain : battle.challengerCaptain;

  if (notifyUser) {
    await Notification.send(
      notifyUser,
      'battle_cancelled',
      `${myName} cancelled the battle`,
      `${myName} has cancelled the upcoming battle.`,
      'Battle',
      battle._id
    );
  }

  res.status(200).json({ success: true, message: 'Battle cancelled.' });
}));

// ==================== @POST /api/battles/:id/ready ====================
// The captain presses "Accept & start battle" (both ready = live)
// First the challenger, then the opponent (or vice versa) - status = live once both are ready
router.post('/:id/ready', protect, wrap('Ready/Start battle', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid battle id');

  const battle = await Battle.findById(req.params.id)
    .populate('challengerTeam', 'captain name members')
    .populate('opponentTeam',   'captain name members');
  if (!battle) return fail(res, 404, 'Battle not found.');
  if (battle.status !== 'accepted') {
    return fail(res, 400, 'Battle must be accepted before starting.');
  }

  const role = getBattleRole(battle, req.user._id);
  if (!role) return fail(res, 403, 'Only a battle captain can start the battle.');

  // Count players in each team: members + captain (captain always plays, even if absent from members)
  const rosterCount = (team) => {
    const memberIds = new Set((team.members || []).map((m) => sid(m)));
    if (team.captain) memberIds.add(sid(team.captain));
    return memberIds.size;
  };
  const chCount = rosterCount(battle.challengerTeam);
  const opCount = rosterCount(battle.opponentTeam);
  if (chCount < MIN_PLAYERS || opCount < MIN_PLAYERS) {
    return fail(
      res, 400,
      `At least ${MIN_PLAYERS} player${MIN_PLAYERS === 1 ? '' : 's'} required in both teams ` +
      `(${battle.challengerTeam.name}: ${chCount}, ${battle.opponentTeam.name}: ${opCount}).`
    );
  }

  if (role === 'challenger') battle.challengerReady = true;
  else                        battle.opponentReady   = true;

  // Live once both are ready
  if (battle.challengerReady && battle.opponentReady) {
    battle.status    = 'live';
    battle.startedAt = new Date();

    // Notify all members + captains of both teams
    const allMemberIds = [
      ...(battle.challengerTeam.members || []),
      ...(battle.opponentTeam.members   || []),
      battle.challengerTeam.captain,
      battle.opponentTeam.captain,
      battle.challengerCaptain,
      battle.opponentCaptain,
    ].filter(Boolean).map((m) => sid(m));
    // De-duplicate
    const uniqueIds = [...new Set(allMemberIds)];

    await Notification.broadcast(
      uniqueIds,
      'battle_started',
      'Battle is LIVE! 🪁',
      `${battle.challengerTeam.name} vs ${battle.opponentTeam.name} has started!`,
      'Battle',
      battle._id
    );
  }

  await battle.save();

  const bothReady = battle.challengerReady && battle.opponentReady;
  res.status(200).json({
    success: true,
    message: bothReady ? 'Battle is now LIVE!' : 'You are ready. Waiting for the other captain.',
    isLive: battle.status === 'live',
    battle: battleDetail(battle, req.user._id),
  });
}));

// ==================== @POST /api/battles/:id/claim-cut ====================
// A kite cut claim during a LIVE match. Who can claim:
//   - a PLAYER of either team  -> only for themselves (they are the winner)
//   - a CAPTAIN                -> for any player(s) of their own team
// body: { winnerPlayerIds?: [], loserPlayerIds: [] }  (legacy: cutPlayerId = winner)
// The opposing captain OR the defeated player approves/rejects it.
router.post('/:id/claim-cut', protect, wrap('Claim cut', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid battle id');

  const battle = await Battle.findById(req.params.id)
    .populate('challengerTeam', 'members name captain')
    .populate('opponentTeam',   'members name captain');
  if (!battle) return fail(res, 404, 'Battle not found.');
  if (battle.status !== 'live') return fail(res, 400, 'Battle is not live.');

  await loadTeamOf(battle, [req.user._id]);
  const uid  = sid(req.user._id);
  const side = sideOf(battle, uid);
  if (!side) return fail(res, 403, 'Only players of these two teams can claim a cut.');

  const myTeam  = side === 'challenger' ? battle.challengerTeam : battle.opponentTeam;
  const oppTeam = side === 'challenger' ? battle.opponentTeam   : battle.challengerTeam;
  const isCaptain = getBattleRole(battle, uid) === side || sid(myTeam.captain) === uid;

  // Bout: winnerIds = players of our team who won, loserIds = players of the opposing team who lost.
  const asIds = (v) => [...new Set((Array.isArray(v) ? v : []).map(String))];
  let winnerIds = asIds(req.body.winnerPlayerIds);
  const loserIds = asIds(req.body.loserPlayerIds);
  const legacy = req.body.cutPlayerId;
  if (!winnerIds.length && legacy && mongoose.isValidObjectId(legacy)) winnerIds = [String(legacy)];

  // A team = its members + its captain (the captain plays too, even if he is not in the members array)
  // User.team decides: people who belong to this team are added, people who belong elsewhere are dropped
  const rosterSet = (team, extra, sideName) => {
    const set = new Set((team.members || []).map(sid));
    if (team.captain) set.add(sid(team.captain));
    if (extra) set.add(sid(extra));
    Object.keys((battle.$locals && battle.$locals.teamOf) || {}).forEach((id) => {
      const hs = homeSide(battle, id);
      if (hs === sideName) set.add(id);
      else if (hs) set.delete(id);
    });
    return set;
  };
  const mySideName  = side;
  const oppSideName = side === 'challenger' ? 'opponent' : 'challenger';
  const myMembers  = rosterSet(myTeam,  side === 'challenger' ? battle.challengerCaptain : battle.opponentCaptain, mySideName);
  const oppMembers = rosterSet(oppTeam, side === 'challenger' ? battle.opponentCaptain   : battle.challengerCaptain, oppSideName);
  myMembers.add(uid);

  // Flow: nobody is a "winner" or "loser" until the match ends. A claim = "one of OUR players
  // cut a kite". The other team then approves / rejects it; on approve OUR team score +1.
  // It is never blocked by team membership; the server just fixes the selection:
  //   cutting player = a player of the claiming team (a normal player = himself;
  //                    a captain may pick any of his team, default = himself)
  //   opponent player = OPTIONAL (who was cut), only kept if he really is in the other team
  const validId = (id) => mongoose.isValidObjectId(id);
  if (!isCaptain) {
    winnerIds = [uid];
  } else {
    winnerIds = winnerIds.filter((id) => validId(id) && myMembers.has(id));
    if (!winnerIds.length) winnerIds = [uid];
  }
  const loserList = loserIds.filter((id) => validId(id) && oppMembers.has(id) && !winnerIds.includes(id));
  loserIds.length = 0;
  loserList.forEach((id) => loserIds.push(id));

  // Atomic push: several players/captains can claim at the same moment without overwriting
  // each other (no full-document save), and the same pending claim is never added twice (double-tap guard).
  const winnerOids = winnerIds.map((i) => new mongoose.Types.ObjectId(i));
  const loserOids  = loserIds.map((i) => new mongoose.Types.ObjectId(i));
  const newCut = {
    _id:           new mongoose.Types.ObjectId(),
    claimedBy:     req.user._id,
    claimedByTeam: myTeam._id,
    claimedByRole: isCaptain ? 'captain' : 'player',
    cutPlayer:     winnerOids[0],
    winners:       winnerOids,
    losers:        loserOids,
    status:        'pending',
    createdAt:     new Date(),
  };
  const pushed = await Battle.findOneAndUpdate(
    {
      _id: battle._id,
      status: 'live',
      cutEvents: {
        $not: {
          $elemMatch: {
            status: 'pending',
            claimedByTeam: myTeam._id,
            winners: { $all: winnerOids, $size: winnerOids.length },
            losers:  loserOids.length ? { $all: loserOids, $size: loserOids.length } : { $size: 0 },
          },
        },
      },
    },
    { $push: { cutEvents: newCut } },
    { new: true }
  );
  if (!pushed) return fail(res, 409, 'This claim is already waiting for approval (or the battle just ended).');

  // To show names in the notification
  const named = await User.find({ _id: { $in: [...winnerIds, ...loserIds] } }).select('name').lean();
  const nameOf = Object.fromEntries(named.map((u) => [String(u._id), u.name]));
  const join = (ids) => ids.map((i) => nameOf[i] || 'Player').join(', ');

  // Notification: the opposing captain + the defeated players (who can also approve/reject)
  const notifyIds = [...new Set([sid(oppTeam.captain), ...loserIds, ...oppMembers])].filter((i) => i && i !== uid);
  if (notifyIds.length) {
    await Notification.broadcast(
      notifyIds,
      'cut_claimed',
      'Kite Cut Claimed! ✂️',
      `${myTeam.name}: ${join(winnerIds)} claims a kite cut${loserIds.length ? ' on ' + join(loserIds) : ''}. Approve or reject.`,
      'Battle',
      battle._id
    );
  }

  res.status(201).json({
    success: true,
    message: isCaptain
      ? 'Cut claimed! Waiting for the opposing side to approve.'
      : 'Your cut was sent! Waiting for the defeated player / opposing captain to approve.',
    cut: {
      id:            newCut._id,
      claimedByTeam: myTeam._id,
      claimedByRole: isCaptain ? 'captain' : 'player',
      status:        'pending',
      createdAt:     newCut.createdAt,
    },
  });
}));

// ==================== @POST /api/battles/:id/cuts/:cutId/respond ====================
// Approve / reject a cut claim. Allowed: the opposing captain OR a defeated player of that cut.
// On approve: team score +1 and the profile stats of every player in the bout are updated live
//   winners: stats.cuts +1, stats.bouts +1   |   losers: stats.cutsLost +1, stats.bouts +1
// body: { action: 'approve' | 'reject', reason?: string }
router.post('/:id/cuts/:cutId/respond', protect, wrap('Respond cut', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id))    return fail(res, 400, 'Invalid battle id');
  if (!mongoose.isValidObjectId(req.params.cutId)) return fail(res, 400, 'Invalid cut id');

  const { action, reason } = req.body;
  if (!['approve', 'reject'].includes(action)) {
    return fail(res, 400, 'Action must be "approve" or "reject"');
  }

  const battle = await Battle.findById(req.params.id)
    .populate('challengerTeam', 'captain members name')
    .populate('opponentTeam',   'captain members name');
  if (!battle) return fail(res, 404, 'Battle not found.');
  if (battle.status !== 'live') return fail(res, 400, 'Battle is not live.');

  const cut = battle.cutEvents.id(req.params.cutId);
  if (!cut) return fail(res, 404, 'Cut event not found.');
  if (cut.status !== 'pending') return fail(res, 400, 'This cut has already been resolved.');

  await loadTeamOf(battle, [req.user._id]);
  const uid = sid(req.user._id);
  const claimerRole   = sid(cut.claimedByTeam) === sid(battle.challengerTeam) ? 'challenger' : 'opponent';
  const responderRole = claimerRole === 'challenger' ? 'opponent' : 'challenger';
  const mySide = sideOf(battle, uid);
  if (mySide !== responderRole) {
    return fail(res, 403, 'Only the opposing side can respond to this cut.');
  }

  const approve = action === 'approve';
  const rejectionReason = approve ? '' : (reason || '').trim();

  // Atomic: resolves only if the cut is still pending -> stats can never be counted twice
  const update = {
    $set: {
      'cutEvents.$.status': approve ? 'approved' : 'rejected',
      'cutEvents.$.resolvedAt': new Date(),
      'cutEvents.$.resolvedBy': req.user._id,
      'cutEvents.$.rejectionReason': rejectionReason,
    },
  };
  if (approve) update.$inc = { [claimerRole === 'challenger' ? 'challengerCuts' : 'opponentCuts']: 1 };

  const updated = await Battle.findOneAndUpdate(
    { _id: battle._id, status: 'live', cutEvents: { $elemMatch: { _id: cut._id, status: 'pending' } } },
    update,
    { new: true }
  );
  if (!updated) return fail(res, 400, 'This cut has already been resolved.');

  const winnerIds = ((cut.winners && cut.winners.length) ? cut.winners : (cut.cutPlayer ? [cut.cutPlayer] : [])).map(sid);
  const loserIds  = (cut.losers || []).map(sid);

  // Player profile stats - updated live
  if (approve) {
    await Promise.all([
      winnerIds.length
        ? User.updateMany({ _id: { $in: winnerIds } }, { $inc: { 'stats.cuts': 1, 'stats.bouts': 1 } })
        : null,
      loserIds.length
        ? User.updateMany({ _id: { $in: loserIds } }, { $inc: { 'stats.cutsLost': 1, 'stats.bouts': 1 } })
        : null,
    ]);
  }

  // Notification to the claimant + the winning players
  const notifyIds = [...new Set([sid(cut.claimedBy), ...winnerIds])].filter((i) => i && i !== uid);
  if (notifyIds.length) {
    await Notification.broadcast(
      notifyIds,
      approve ? 'cut_approved' : 'cut_rejected',
      approve ? 'Cut Approved! +100 ✅' : 'Cut Rejected ❌',
      approve ? 'Your kite cut was approved!' : `Cut rejected: ${rejectionReason || 'No reason given'}`,
      'Battle',
      battle._id
    );
  }

  // Match format 5 / 7 / 9: tell both captains when a side reaches the target
  const targetReached = approve && !!updated.targetScore &&
    (updated.challengerCuts >= updated.targetScore || updated.opponentCuts >= updated.targetScore);
  if (targetReached) {
    const caps = [updated.challengerCaptain, updated.opponentCaptain, battle.challengerTeam.captain, battle.opponentTeam.captain]
      .filter(Boolean).map(sid);
    await Notification.broadcast(
      [...new Set(caps)],
      'target_reached',
      `Target ${updated.targetScore} reached! 🏆`,
      `A side has reached ${updated.targetScore} cuts (${updated.challengerCuts}-${updated.opponentCuts}). End the match to confirm the winner.`,
      'Battle',
      battle._id
    );
  }

  res.status(200).json({
    success: true,
    targetReached,
    message: approve ? 'Cut approved! Score and player stats updated.' : 'Cut rejected.',
    challengerCuts: updated.challengerCuts,
    opponentCuts:   updated.opponentCuts,
    cut: { id: cut._id, status: approve ? 'approved' : 'rejected', rejectionReason },
  });
}));

// ==================== @POST /api/battles/:id/end ====================
// The captain ends the battle
// Winner is decided automatically: the side with more cuts wins, equal = tie
router.post('/:id/end', protect, wrap('End battle', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid battle id');

  const battle = await Battle.findById(req.params.id)
    .populate('challengerTeam', 'name')
    .populate('opponentTeam',   'name');
  if (!battle) return fail(res, 404, 'Battle not found.');
  if (battle.status !== 'live') return fail(res, 400, 'Battle is not live.');

  const role = getBattleRole(battle, req.user._id);
  if (!role) return fail(res, 403, 'Only a battle captain can end the battle.');

  // Decide the winner
  let winner = 'tie';
  if (battle.challengerCuts > battle.opponentCuts) winner = 'challenger';
  else if (battle.opponentCuts > battle.challengerCuts) winner = 'opponent';

  battle.status  = 'final';
  battle.winner  = winner;
  battle.endedAt = new Date();
  await battle.save();

  // Update team stats
  const challResult = winner === 'challenger' ? 'W' : winner === 'tie' ? 'T' : 'L';
  const oppResult   = winner === 'opponent'   ? 'W' : winner === 'tie' ? 'T' : 'L';

  // Build the playerCuts object (ignore pending cuts, only approved).
  // Winning player gets +1 cut, losing player gets 0 (but their matchesPlayed increases).
  const approvedCuts = battle.cutEvents.filter((c) => c.status === 'approved');
  const challPlayerCuts = {};
  const oppPlayerCuts   = {};
  for (const c of approvedCuts) {
    const winnerIsChall = sid(c.claimedByTeam) === sid(battle.challengerTeam._id);
    const winMap  = winnerIsChall ? challPlayerCuts : oppPlayerCuts;
    const loseMap = winnerIsChall ? oppPlayerCuts   : challPlayerCuts;
    const winners = (c.winners && c.winners.length) ? c.winners : (c.cutPlayer ? [c.cutPlayer] : []);
    for (const w of winners) winMap[sid(w)] = (winMap[sid(w)] || 0) + 1;
    for (const l of (c.losers || [])) loseMap[sid(l)] = loseMap[sid(l)] || 0;
  }

  await Promise.all([
    Team.recordResult(battle.challengerTeam._id, {
      result: challResult,
      cutsScored:    battle.challengerCuts,
      cutsConceded:  battle.opponentCuts,
      playerCuts:    challPlayerCuts,
    }),
    Team.recordResult(battle.opponentTeam._id, {
      result: oppResult,
      cutsScored:    battle.opponentCuts,
      cutsConceded:  battle.challengerCuts,
      playerCuts:    oppPlayerCuts,
    }),
  ]);

  // User stats update (matches + wins)
  const challCaptainUpdate = { $inc: { 'stats.matches': 1 } };
  const oppCaptainUpdate   = { $inc: { 'stats.matches': 1 } };
  if (challResult === 'W') challCaptainUpdate['$inc']['stats.wins'] = 1;
  if (oppResult   === 'W') oppCaptainUpdate['$inc']['stats.wins']   = 1;

  await Promise.all([
    User.updateMany({ team: battle.challengerTeam._id }, { $inc: { 'stats.matches': 1, ...(challResult === 'W' ? { 'stats.wins': 1 } : {}) } }),
    User.updateMany({ team: battle.opponentTeam._id   }, { $inc: { 'stats.matches': 1, ...(oppResult   === 'W' ? { 'stats.wins': 1 } : {}) } }),
  ]);

  // Notification to the members of both teams
  const [challTeamFull, oppTeamFull] = await Promise.all([
    Team.findById(battle.challengerTeam._id).select('members'),
    Team.findById(battle.opponentTeam._id).select('members'),
  ]);
  const allMemberIds = [
    ...(challTeamFull?.members || []),
    ...(oppTeamFull?.members   || []),
  ].map(sid);

  const winnerName = winner === 'challenger' ? battle.challengerTeam.name
                   : winner === 'opponent'   ? battle.opponentTeam.name
                   : null;
  const notifBody = winner === 'tie'
    ? `${battle.challengerTeam.name} vs ${battle.opponentTeam.name} ended in a TIE!`
    : `${winnerName} won the battle! 🪁`;

  await Notification.broadcast(allMemberIds, 'battle_ended', 'Battle Ended!', notifBody, 'Battle', battle._id);

  res.status(200).json({
    success: true,
    message: winner === 'tie' ? "It's a tie!" : `${winnerName} wins!`,
    winner,
    challengerCuts: battle.challengerCuts,
    opponentCuts:   battle.opponentCuts,
  });
}));

// ==================== MATCH CHAT (live, captains + players of both teams) ====================
// The app polls GET /:id/chat?after=<lastMessageId> every ~2s, so messages show up almost instantly.

// Which side is this user on? Captain / player of a team, or 'viewer' (anyone else can chat too)
const chatSide = (battle, user) => {
  const uid = sid(user._id);
  const cTeam = sid(battle.challengerTeam);
  const oTeam = sid(battle.opponentTeam);
  const myTeam = user.team ? sid(user.team) : '';
  if (sid(battle.challengerCaptain) === uid) return { side: 'challenger', captain: true };
  if (sid(battle.opponentCaptain) === uid) return { side: 'opponent', captain: true };
  if (myTeam && myTeam === cTeam) return { side: 'challenger', captain: false };
  if (myTeam && myTeam === oTeam) return { side: 'opponent', captain: false };
  return { side: 'viewer', captain: false };
};

const chatOut = (c, myId) => ({
  id: c._id,
  text: c.text,
  createdAt: c.createdAt,
  mine: sid(c.from) === sid(myId),
  userId: sid(c.from),
  name: c.fromName || 'Player',
  side: c.side,
  teamTag: c.teamTag || '',
  isCaptain: !!c.isCaptain,
});

router.get('/:id/chat', protect, wrap('Match chat read', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid battle id');
  const battle = await Battle.findById(req.params.id)
    .select('status challengerTeam opponentTeam challengerCaptain opponentCaptain').lean();
  if (!battle) return fail(res, 404, 'Match not found.');
  const me = chatSide(battle, req.user);
  if (!me) return fail(res, 403, 'You cannot use this chat.');

  const q = { battle: battle._id };
  const after = String(req.query.after || '');
  if (after && mongoose.isValidObjectId(after)) q._id = { $gt: after };
  let list;
  if (q._id) list = await MatchChat.find(q).sort({ _id: 1 }).limit(100).lean();
  else list = (await MatchChat.find(q).sort({ _id: -1 }).limit(80).lean()).reverse(); // first load: latest 80

  res.json({
    success: true,
    canSend: ['pending', 'accepted', 'live'].includes(battle.status),
    status: battle.status,
    mySide: me.side,
    messages: list.map((c) => chatOut(c, req.user._id)),
  });
}));

router.post('/:id/chat', protect, wrap('Match chat send', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid battle id');
  const text = String((req.body && req.body.text) || '').trim().slice(0, 500);
  if (!text) return fail(res, 400, 'Type a message first.');

  const battle = await Battle.findById(req.params.id)
    .populate('challengerTeam', 'tag name').populate('opponentTeam', 'tag name');
  if (!battle) return fail(res, 404, 'Match not found.');
  if (!['pending', 'accepted', 'live'].includes(battle.status)) return fail(res, 400, 'This match has ended - chat is closed.');
  const me = chatSide(battle, req.user);
  if (!me) return fail(res, 403, 'You cannot use this chat.');

  let t = me.side === 'challenger' ? battle.challengerTeam : me.side === 'opponent' ? battle.opponentTeam : null;
  if (!t && req.user.team) t = await Team.findById(sid(req.user.team)).select('tag name').lean(); // viewer: show their own team tag
  const c = await MatchChat.create({
    battle: battle._id, from: req.user._id, fromName: req.user.name || 'Player',
    side: me.side, teamTag: (t && (t.tag || t.name)) || '', isCaptain: me.captain, text,
  });
  res.status(201).json({ success: true, message: chatOut(c, req.user._id) });
}));

module.exports = router;
