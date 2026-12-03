const mongoose = require('mongoose');

// Every change of a user's referral points (history shown in the app)
//   referral_reward : +  a friend joined with my code
//   welcome_bonus   : +  I joined with a friend's code
//   redeem          : -  points used for a shop order
//   refund          : +  points given back (order cancelled / failed)
const PointLedgerSchema = new mongoose.Schema({
  user:   { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  type:   { type: String, enum: ['referral_reward', 'welcome_bonus', 'redeem', 'refund'], required: true },
  points: { type: Number, required: true },           // + earned, - spent
  note:   { type: String, default: '' },
  balanceAfter: { type: Number, default: 0 },
  refUser: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
  order:   { type: mongoose.Schema.Types.ObjectId, ref: 'Order', default: null },
  createdAt: { type: Date, default: Date.now },
});
PointLedgerSchema.index({ user: 1, createdAt: -1 });

module.exports = mongoose.model('PointLedger', PointLedgerSchema);
