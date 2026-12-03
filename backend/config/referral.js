// ============================================================
// Refer & Earn - settings + helpers.   1 point = Rs 1 discount in the shop.
// Change the numbers below (or set the env vars on Render) - no app update needed.
// KEEP maxRedeemPercent IN SYNC with ReferralConfig in lib/services/referral_service.dart
// ============================================================
const User = require('../models/User');
const PointLedger = require('../models/PointLedger');
const Notification = require('../models/Notification');

const num = (v, d) => (Number.isFinite(Number(v)) && v !== undefined && v !== '' ? Number(v) : d);

const CONFIG = {
  referrerReward: num(process.env.REFERRAL_REFERRER_POINTS, 50), // the person who shared the code
  newUserBonus:   num(process.env.REFERRAL_NEWUSER_POINTS, 25),  // the friend who joined with the code
  maxRedeemPercent: num(process.env.REFERRAL_MAX_REDEEM_PERCENT, 50), // max % of the cart value payable with points
  applyWindowDays: 7,                                            // a new user can still enter a code for 7 days
};

const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no 0/O/1/I - easy to read out loud
const makeCode = () => 'GC' + Array.from({ length: 6 }, () => ALPHABET[Math.floor(Math.random() * ALPHABET.length)]).join('');

// Unique code for a user (created once, then kept forever)
async function ensureCode(user) {
  if (user.referralCode) return user.referralCode;
  for (let i = 0; i < 8; i++) {
    const code = makeCode();
    if (await User.exists({ referralCode: code })) continue;
    try {
      const r = await User.updateOne({ _id: user._id, referralCode: { $in: [null, ''] } }, { $set: { referralCode: code } });
      if (r.modifiedCount === 1) { user.referralCode = code; return code; }
      const fresh = await User.findById(user._id).select('referralCode').lean();
      if (fresh && fresh.referralCode) { user.referralCode = fresh.referralCode; return fresh.referralCode; }
    } catch (e) { /* duplicate code, try another */ }
  }
  throw new Error('Could not create a referral code');
}

const normCode = (c) => String(c || '').trim().toUpperCase().replace(/[^A-Z0-9]/g, '');

async function findReferrer(code) {
  const c = normCode(code);
  if (!c) return null;
  return User.findOne({ referralCode: c, isVerified: true }).select('_id name referralCode');
}

// Add / remove points (atomic) + write the history line
async function addPoints(userId, points, type, note, extra = {}) {
  if (!points) return null;
  const u = await User.findOneAndUpdate({ _id: userId }, { $inc: { referralPoints: points } }, { new: true }).select('referralPoints');
  await PointLedger.create({ user: userId, type, points, note, balanceAfter: u ? u.referralPoints : 0, ...extra });
  return u;
}

// Called ONCE when a referred user verifies the email: both get their points.
async function rewardSignup(user) {
  if (!user.referredBy) return;
  // atomic guard - the reward can never be paid twice
  const claim = await User.updateOne({ _id: user._id, referralRewarded: { $ne: true } }, { $set: { referralRewarded: true } });
  if (claim.modifiedCount !== 1) return;
  const referrer = await User.findById(user.referredBy).select('_id name');
  if (!referrer) return;
  await addPoints(referrer._id, CONFIG.referrerReward, 'referral_reward', `${user.name} joined with your code`, { refUser: user._id });
  await addPoints(user._id, CONFIG.newUserBonus, 'welcome_bonus', `Welcome bonus - joined with ${referrer.name}'s code`, { refUser: referrer._id });
  Notification.send(referrer._id, 'referral_reward', `🎉 You earned ${CONFIG.referrerReward} points`,
    `${user.name} joined Gulabi Charkhi with your code. Use the points for a discount in the shop.`).catch(() => {});
}

// How many points can be used on this subtotal?
const maxRedeemable = (balance, subtotal) =>
  Math.max(0, Math.min(Math.floor(balance || 0), Math.floor((subtotal * CONFIG.maxRedeemPercent) / 100)));

module.exports = { CONFIG, ensureCode, normCode, findReferrer, addPoints, rewardSignup, maxRedeemable };
