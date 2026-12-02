const mongoose = require('mongoose');

// Product insurance (manja / kite / equipment damage or loss claims)
const InsuranceClaimSchema = new mongoose.Schema({
  user:        { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  productName: { type: String, required: true, trim: true, maxlength: 120 },
  orderRef:    { type: String, trim: true, maxlength: 60, default: '' },
  issue:       { type: String, required: true, trim: true, maxlength: 1000 },
  proofUrl:    { type: String, trim: true, maxlength: 500, default: '' },
  phone:       { type: String, trim: true, maxlength: 20, default: '' },
  status:      { type: String, enum: ['submitted', 'in_review', 'approved', 'rejected'], default: 'submitted' },
  adminNote:   { type: String, default: '' },
  createdAt:   { type: Date, default: Date.now },
});

module.exports = mongoose.model('InsuranceClaim', InsuranceClaimSchema);
