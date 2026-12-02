// ============================================================
// models/Vendor.js — Vendor (seller) accounts
// Vendors register here, admin approves them, then they can:
//   - Create a shop  (VendorShop)
//   - Add products   (VendorProduct)
// ============================================================

const mongoose = require('mongoose');
const bcrypt   = require('bcryptjs');

const VendorSchema = new mongoose.Schema({
  name:  { type: String, required: true, trim: true, maxlength: 80 },
  email: { type: String, required: true, unique: true, lowercase: true, trim: true },
  phone: { type: String, trim: true, default: '' },
  password: { type: String, required: true, minlength: 6, select: false },

  // Business info
  businessName:    { type: String, trim: true, default: '' },
  businessAddress: { type: String, trim: true, default: '' },
  city:            { type: String, trim: true, default: '' },
  gstNumber:       { type: String, trim: true, default: '' },

  // Admin approval status
  status: {
    type: String,
    enum: ['pending', 'approved', 'rejected', 'suspended'],
    default: 'pending',
  },
  adminNote: { type: String, default: '' }, // reason for rejection / suspension

  // The vendor's shop (one vendor = one shop for now)
  shop: { type: mongoose.Schema.Types.ObjectId, ref: 'VendorShop', default: null },

  // Stats (denormalized for fast admin dashboard)
  stats: {
    totalProducts: { type: Number, default: 0 },
    totalOrders:   { type: Number, default: 0 },
    totalRevenue:  { type: Number, default: 0 },
  },

  createdAt: { type: Date, default: Date.now },
});

VendorSchema.pre('save', async function () {
  if (!this.isModified('password')) return;
  const salt = await bcrypt.genSalt(12);
  this.password = await bcrypt.hash(this.password, salt);
});

VendorSchema.methods.comparePassword = function (entered) {
  return bcrypt.compare(entered, this.password);
};

module.exports = mongoose.model('Vendor', VendorSchema);
