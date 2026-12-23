const mongoose = require('mongoose');

// One cloud backup of the Kaata (ledger) per user.
// The ledger itself lives on the phone (works offline); this is only the optional backup,
// so the person can restore it on a new phone.
const KaataBackupSchema = new mongoose.Schema({
  user:        { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, unique: true, index: true },
  data:        { type: String, required: true },          // the whole ledger as a JSON string
  sizeBytes:   { type: Number, default: 0 },
  peopleCount: { type: Number, default: 0 },
  entryCount:  { type: Number, default: 0 },
  updatedAt:   { type: Date, default: Date.now },
});

module.exports = mongoose.model('KaataBackup', KaataBackupSchema);
