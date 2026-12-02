const mongoose = require('mongoose');

// ============================================================
// Tournament Model
// Associations create sanctioned tournaments
// In the app: Association tab > Sanctioned Tournaments list
// Status: registrations_open | invite_only | waitlist | closed | ongoing | finished
// ============================================================

const TournamentSchema = new mongoose.Schema({
  title: { type: String, required: true, trim: true, maxlength: 100 },

  // Schedule
  date: { type: Date, required: true },

  // Venue
  venue: { type: String, trim: true, maxlength: 100, default: '' },
  area:  { type: String, trim: true, maxlength: 100, default: '' }, // e.g. "Amer Road"

  // GPS (for Matches near you / distance filter)
  location: {
    type: { type: String, enum: ['Point'], default: 'Point' },
    coordinates: { type: [Number], default: [0, 0] }, // [lng, lat]
  },

  // Registration status badge (shown in the app)
  registrationStatus: {
    type: String,
    enum: ['registrations_open', 'invite_only', 'waitlist', 'closed'],
    default: 'registrations_open',
  },

  // Linked association (optional)
  association: { type: mongoose.Schema.Types.ObjectId, ref: 'Association', default: null },

  // Description / rules
  description: { type: String, trim: true, maxlength: 1000, default: '' },

  // Match format used in the tournament: 0 = open, 5 / 7 / 9 = first to N cuts
  targetScore: { type: Number, enum: [0, 5, 7, 9], default: 0 },

  // Tournament scoring (entered by an admin): rank, points and cuts of every team
  results: [{
    team:   { type: mongoose.Schema.Types.ObjectId, ref: 'Team' },
    rank:   { type: Number, default: 0 },
    points: { type: Number, default: 0 },
    cuts:   { type: Number, default: 0 },
  }],

  // Announcements shown in Menu > Tournaments > Updates (also sent as notifications)
  notices: [{
    title: { type: String, trim: true, maxlength: 120 },
    body:  { type: String, trim: true, maxlength: 500, default: '' },
    createdAt: { type: Date, default: Date.now },
  }],

  // Registered teams
  registeredTeams: [{ type: mongoose.Schema.Types.ObjectId, ref: 'Team' }],

  createdAt: { type: Date, default: Date.now },
}, { timestamps: true });

TournamentSchema.index({ location: '2dsphere' });
TournamentSchema.index({ date: 1 });

module.exports = mongoose.model('Tournament', TournamentSchema);
