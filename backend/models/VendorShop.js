// ============================================================
// models/VendorShop.js — A vendor's storefront
// One vendor → one shop. Shown in the app's "Shop" tab.
// ============================================================

const mongoose = require('mongoose');

const VendorShopSchema = new mongoose.Schema({
  vendor:      { type: mongoose.Schema.Types.ObjectId, ref: 'Vendor', required: true, unique: true },
  name:        { type: String, required: true, trim: true, maxlength: 100 },
  tagline:     { type: String, trim: true, default: '', maxlength: 200 }, // shown below name
  description: { type: String, trim: true, default: '' },
  city:        { type: String, trim: true, default: '' },

  // Visual identity
  logo:        { type: String, default: '' },   // image URL
  banner:      { type: String, default: '' },   // cover image URL
  colors:      { type: [String], default: ['#E93D95', '#A64CF5'] }, // gradient colours

  // Admin approval (admin must also approve the shop separately so they can review branding)
  active: { type: Boolean, default: false }, // set true by admin

  // Ratings (recalculated whenever a product rating is updated)
  rating:      { type: Number, default: 0, min: 0, max: 5 },
  ratingCount: { type: Number, default: 0 },

  createdAt: { type: Date, default: Date.now },
});

module.exports = mongoose.model('VendorShop', VendorShopSchema);
