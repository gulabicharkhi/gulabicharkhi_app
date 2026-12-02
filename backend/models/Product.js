const mongoose = require('mongoose');

// Shop product (Home > Kite Shop, Shop tab)
const ProductSchema = new mongoose.Schema({
  name:        { type: String, required: true, trim: true, maxlength: 120 },
  category:    { type: String, enum: ['manjha', 'kites', 'kits', 'accessories'], required: true },
  price:       { type: Number, required: true, min: 0 },
  mrp:         { type: Number, default: 0 },          // original price (for the discount badge)
  tag:         { type: String, trim: true, default: '' }, // "Best Seller", "New"...
  rating:      { type: Number, default: 0, min: 0, max: 5 },
  reviews:     { type: Number, default: 0 },
  stock:       { type: Number, default: 100 },
  description: { type: String, trim: true, default: '' },
  // Real photo URL. If empty, the app draws a kite / spool illustration instead.
  image:       { type: String, default: '' },
  // Two hex colours used for the illustration background
  colors:      { type: [String], default: ['#E93D95', '#A64CF5'] },
  featured:    { type: Boolean, default: false },     // shown on the Home page
  active:      { type: Boolean, default: true },
  createdAt:   { type: Date, default: Date.now },
});

module.exports = mongoose.model('Product', ProductSchema);
