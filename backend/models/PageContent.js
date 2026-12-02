const mongoose = require('mongoose');

// Editable text of the static Menu pages (admins edit it from inside the app).
//   rules       - Rules & Regulations
//   scoring     - Kite Scoring Rules
//   onboarding  - Getting Started steps
//   insurance   - Product Insurance "what is covered" text
// `data` is validated / cleaned in routes/hub.js (see config/pageDefaults.js for the shapes).
const PageContentSchema = new mongoose.Schema({
  key:       { type: String, enum: ['rules', 'scoring', 'onboarding', 'insurance'], required: true, unique: true },
  data:      { type: mongoose.Schema.Types.Mixed, required: true },
  updatedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
  updatedAt: { type: Date, default: Date.now },
});

module.exports = mongoose.model('PageContent', PageContentSchema);
