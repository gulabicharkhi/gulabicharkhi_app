const mongoose = require('mongoose');

// Live chat inside one match: captains + players of BOTH teams talk in the same room
const MatchChatSchema = new mongoose.Schema({
  battle:   { type: mongoose.Schema.Types.ObjectId, ref: 'Battle', required: true, index: true },
  from:     { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
  fromName: { type: String, default: '' },
  side:     { type: String, enum: ['challenger', 'opponent', 'viewer'], required: true },
  teamTag:  { type: String, default: '' },
  isCaptain:{ type: Boolean, default: false },
  text:     { type: String, required: true, trim: true, maxlength: 500 },
  createdAt:{ type: Date, default: Date.now },
});
MatchChatSchema.index({ battle: 1, _id: 1 });

module.exports = mongoose.model('MatchChat', MatchChatSchema);
