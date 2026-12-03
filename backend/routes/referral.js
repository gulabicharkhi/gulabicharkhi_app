const express = require('express');
const User = require('../models/User');
const PointLedger = require('../models/PointLedger');
const { protect } = require('../middleware/authMiddleware');
const { CONFIG, ensureCode, findReferrer, rewardSignup, normCode } = require('../config/referral');

// ============================================================
// Refer & Earn   (mounted at /api/referral)
//   GET  /me      my code, points balance, friends invited, history, rules
//   POST /apply   { code }  a new user enters a friend's code after signup (within 7 days)
// Points are spent in the shop: POST /api/orders { ..., usePoints: true }
// ============================================================

const router = express.Router();
const fail = (res, status, message) => res.status(status).json({ success: false, message });
const wrap = (label, fn) => async (req, res) => {
  try { await fn(req, res); } catch (e) {
    console.error(`${label} error:`, e);
    if (!res.headersSent) fail(res, 500, 'Something went wrong. Try again.');
  }
};

const canApply = (u) => {
  if (u.referredBy || u.referralRewarded) return false;
  const ageDays = (Date.now() - new Date(u.createdAt).getTime()) / 86400000;
  return ageDays <= CONFIG.applyWindowDays;
};

router.get('/me', protect, wrap('Referral me', async (req, res) => {
  const me = await User.findById(req.user._id).select('name referralCode referralPoints referredBy referralRewarded createdAt');
  const code = await ensureCode(me);
  const [invited, earnedAgg, history] = await Promise.all([
    User.countDocuments({ referredBy: me._id, referralRewarded: true }),
    PointLedger.aggregate([{ $match: { user: me._id, type: 'referral_reward' } }, { $group: { _id: null, total: { $sum: '$points' } } }]),
    PointLedger.find({ user: me._id }).sort({ createdAt: -1 }).limit(40).lean(),
  ]);
  res.json({
    success: true,
    code,
    points: me.referralPoints || 0,
    invited,
    totalEarned: earnedAgg[0] ? earnedAgg[0].total : 0,
    canApplyCode: canApply(me),
    config: { referrerReward: CONFIG.referrerReward, newUserBonus: CONFIG.newUserBonus, maxRedeemPercent: CONFIG.maxRedeemPercent },
    shareText:
      `🪁 Join me on Gulabi Charkhi - the Kite Battle Arena!\n` +
      `Use my referral code ${code} while signing up and get ${CONFIG.newUserBonus} bonus points for the kite shop.`,
    history: history.map((h) => ({ id: h._id, type: h.type, points: h.points, note: h.note, balanceAfter: h.balanceAfter, createdAt: h.createdAt })),
  });
}));

router.post('/apply', protect, wrap('Referral apply', async (req, res) => {
  const me = await User.findById(req.user._id).select('name referralCode referredBy referralRewarded createdAt');
  if (!canApply(me)) return fail(res, 400, 'A referral code can only be added once, within 7 days of joining.');
  const code = normCode(req.body && req.body.code);
  if (!code) return fail(res, 400, 'Enter a referral code.');
  if (me.referralCode && me.referralCode === code) return fail(res, 400, 'You cannot use your own code.');
  const referrer = await findReferrer(code);
  if (!referrer) return fail(res, 404, 'This referral code is not valid.');
  if (String(referrer._id) === String(me._id)) return fail(res, 400, 'You cannot use your own code.');
  const rr = await User.findById(referrer._id).select('referredBy');
  if (rr && rr.referredBy && String(rr.referredBy) === String(me._id)) return fail(res, 400, 'This code cannot be used.');

  me.referredBy = referrer._id;
  await me.save();
  await rewardSignup(me);
  const fresh = await User.findById(me._id).select('referralPoints');
  res.json({
    success: true,
    message: `Code applied! You got ${CONFIG.newUserBonus} points.`,
    points: fresh.referralPoints || 0,
  });
}));

module.exports = router;
