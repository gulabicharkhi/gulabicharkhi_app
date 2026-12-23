const express = require('express');
const KaataBackup = require('../models/KaataBackup');
const { protect } = require('../middleware/authMiddleware');

// ============================================================
// Kaata (digital ledger) - optional cloud backup
//   GET    /api/kaata/backup   -> latest backup of the logged-in user
//   PUT    /api/kaata/backup   -> save / replace the backup   { data: "<json string>" }
//   DELETE /api/kaata/backup   -> delete the cloud copy
// The ledger is kept on the phone, so the app works with no internet.
// ============================================================

const router = express.Router();
const MAX_BYTES = 4 * 1024 * 1024; // 4 MB per user

const fail = (res, status, message) => res.status(status).json({ success: false, message });
const wrap = (label, fn) => async (req, res) => {
  try { await fn(req, res); } catch (error) {
    console.error(`${label} error:`, error);
    if (!res.headersSent) fail(res, 500, 'Something went wrong. Try again.');
  }
};

router.get('/backup', protect, wrap('Kaata backup get', async (req, res) => {
  const b = await KaataBackup.findOne({ user: req.user._id }).lean();
  if (!b) return res.json({ success: true, data: null, message: 'No backup found for this account.' });
  res.json({
    success: true,
    data: b.data,
    updatedAt: b.updatedAt,
    peopleCount: b.peopleCount,
    entryCount: b.entryCount,
  });
}));

router.put('/backup', protect, wrap('Kaata backup save', async (req, res) => {
  const data = req.body && req.body.data;
  if (typeof data !== 'string' || !data.trim()) return fail(res, 400, 'Nothing to back up.');
  const size = Buffer.byteLength(data, 'utf8');
  if (size > MAX_BYTES) return fail(res, 413, 'Your Kaata is too large to back up.');

  let parsed;
  try { parsed = JSON.parse(data); } catch (_) { return fail(res, 400, 'Backup data is not valid.'); }
  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) return fail(res, 400, 'Backup data is not valid.');

  const now = new Date();
  await KaataBackup.findOneAndUpdate(
    { user: req.user._id },
    {
      user: req.user._id,
      data,
      sizeBytes: size,
      peopleCount: Array.isArray(parsed.people) ? parsed.people.length : 0,
      entryCount: Array.isArray(parsed.entries) ? parsed.entries.length : 0,
      updatedAt: now,
    },
    { upsert: true, new: true, setDefaultsOnInsert: true }
  );
  res.json({ success: true, message: 'Backup saved.', updatedAt: now });
}));

router.delete('/backup', protect, wrap('Kaata backup delete', async (req, res) => {
  await KaataBackup.deleteOne({ user: req.user._id });
  res.json({ success: true, message: 'Cloud backup deleted.' });
}));

module.exports = router;
