const mongoose = require('mongoose');

// One model for all the "feed" style pages of the Menu:
//   community   - kite flyers community posts (any user)
//   screenshot  - match / tournament screenshots with a link (any user)
//   event       - kite events (admin)
//   senior      - senior player introductions (admin)
//   vlog        - vlogs (admin)
//   stream      - live streams / recordings (admin)
const ContentSchema = new mongoose.Schema({
  type:  { type: String, enum: ['community', 'screenshot', 'event', 'senior', 'vlog', 'stream'], required: true, index: true },
  title: { type: String, required: true, trim: true, maxlength: 140 },
  body:  { type: String, trim: true, maxlength: 2000, default: '' },
  url:      { type: String, trim: true, maxlength: 500, default: '' },   // vlog / stream / screenshot link
  imageUrl: { type: String, trim: true, maxlength: 500, default: '' },   // photo URL
  place:    { type: String, trim: true, maxlength: 120, default: '' },   // events
  eventDate: { type: Date, default: null },                              // events
  live:     { type: Boolean, default: false },                            // streams: currently live
  startedAt:   { type: Date, default: null },                            // streams: when it went live
  endedAt:     { type: Date, default: null },                            // streams: when it was ended
  scheduledAt: { type: Date, default: null },                            // streams: upcoming start time
  peakViewers: { type: Number, default: 0 },                             // streams: highest viewers at once
  chatEnabled: { type: Boolean, default: true },                         // streams: live chat on / off
  // Screenshots can be linked to a match / tournament
  refType: { type: String, default: null },
  refId:   { type: mongoose.Schema.Types.ObjectId, default: null },
  author:     { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
  authorName: { type: String, default: '' },
  likes: [{ type: mongoose.Schema.Types.ObjectId, ref: 'User' }],
  active: { type: Boolean, default: true },
  createdAt: { type: Date, default: Date.now },
});
ContentSchema.index({ type: 1, createdAt: -1 });

module.exports = mongoose.model('Content', ContentSchema);
