// ============================================================
// One-time backfill: recompute the player profile stats
// (stats.cuts, stats.cutsLost, stats.bouts) from all APPROVED cuts of existing battles.
//
//   cd backend
//   npm run backfill:players
//
// Safe to run again - it recomputes from scratch each time (does not add on top).
// New matches update these stats live, so you only need this once for old matches.
// ============================================================
require('dotenv').config({ path: require('path').join(__dirname, '..', '.env') });
const mongoose = require('mongoose');
const User = require('../models/User');
const Battle = require('../models/Battle');

(async () => {
  await mongoose.connect(process.env.MONGODB_URI || 'mongodb://localhost:27017/gulabi_charkhi');
  const tally = {}; // userId -> { cuts, cutsLost, bouts }
  const t = (id) => (tally[id] = tally[id] || { cuts: 0, cutsLost: 0, bouts: 0 });

  const battles = await Battle.find({ 'cutEvents.status': 'approved' }).select('cutEvents').lean();
  for (const b of battles) {
    for (const c of b.cutEvents) {
      if (c.status !== 'approved') continue;
      const winners = (c.winners && c.winners.length) ? c.winners : (c.cutPlayer ? [c.cutPlayer] : []);
      winners.forEach((u) => { const x = t(String(u)); x.cuts += 1; x.bouts += 1; });
      (c.losers || []).forEach((u) => { const x = t(String(u)); x.cutsLost += 1; x.bouts += 1; });
    }
  }

  await User.updateMany({}, { $set: { 'stats.cuts': 0, 'stats.cutsLost': 0, 'stats.bouts': 0 } });
  const ops = Object.entries(tally).map(([id, x]) => ({
    updateOne: { filter: { _id: id }, update: { $set: { 'stats.cuts': x.cuts, 'stats.cutsLost': x.cutsLost, 'stats.bouts': x.bouts } } },
  }));
  if (ops.length) await User.bulkWrite(ops);

  console.log(`Done. ${battles.length} battles scanned, ${ops.length} players updated.`);
  await mongoose.disconnect();
})().catch((e) => { console.error(e); process.exit(1); });
