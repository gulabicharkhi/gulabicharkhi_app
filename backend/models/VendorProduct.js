// ============================================================
// models/VendorProduct.js — Products listed by vendors
// These are separate from the platform's own Product model.
// Admin can deactivate any VendorProduct.
// ============================================================

const mongoose = require('mongoose');

const VendorProductSchema = new mongoose.Schema({
  vendor: { type: mongoose.Schema.Types.ObjectId, ref: 'Vendor',     required: true, index: true },
  shop:   { type: mongoose.Schema.Types.ObjectId, ref: 'VendorShop', required: true, index: true },

  name:        { type: String, required: true, trim: true, maxlength: 120 },
  category:    { type: String, enum: ['manjha', 'kites', 'kits', 'accessories', 'other'], required: true },
  price:       { type: Number, required: true, min: 0 },
  mrp:         { type: Number, default: 0 },
  tag:         { type: String, trim: true, default: '' },
  description: { type: String, trim: true, default: '' },
  image:       { type: String, default: '' },
  colors:      { type: [String], default: ['#E93D95', '#A64CF5'] },
  stock:       { type: Number, default: 100, min: 0 },
  featured:    { type: Boolean, default: false },

  rating:  { type: Number, default: 0, min: 0, max: 5 },
  reviews: { type: Number, default: 0 },

  // Admin can hide a product without deleting it
  active:       { type: Boolean, default: true },
  adminBlocked: { type: Boolean, default: false },

  createdAt: { type: Date, default: Date.now },
});

// Convenience: a product is visible in the app when both flags are fine
VendorProductSchema.virtual('visible').get(function () {
  return this.active && !this.adminBlocked;
});

module.exports = mongoose.model('VendorProduct', VendorProductSchema);
