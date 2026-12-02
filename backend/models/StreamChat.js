const mongoose = require('mongoose');

// Live chat messages of a stream (Content with type 'stream').
// Old messages are removed automatically after 7 days.
const StreamChatSchema = new mongoose.Schema({
  stream:   { type: mongoose.Schema.Types.ObjectId, ref: 'Content', required: true, index: true },
  user:     { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
  userName: { type: String, default: 'Player' },
  isAdmin:  { type: Boolean, default: false },
  text:     { type: String, required: true, trim: true, maxlength: 300 },
  createdAt: { type: Date, default: Date.now, expires: 60 * 60 * 24 * 7 },
});
StreamChatSchema.index({ stream: 1, createdAt: 1 });

module.exports = mongoose.model('StreamChat', StreamChatSchema);
