// ============================================================
// models/VendorOrder.js — Orders placed for vendor products
// When a user buys a VendorProduct, one VendorOrder is created
// per vendor in the cart (like Amazon splits orders by seller).
// ============================================================

const mongoose = require('mongoose');

const VendorOrderSchema = new mongoose.Schema({
  orderNo: { type: String, unique: true, index: true },

  user:   { type: mongoose.Schema.Types.ObjectId, ref: 'User',       required: true, index: true },
  vendor: { type: mongoose.Schema.Types.ObjectId, ref: 'Vendor',     required: true, index: true },
  shop:   { type: mongoose.Schema.Types.ObjectId, ref: 'VendorShop', required: true },

  items: [
    {
      _id:      false,
      product:  { type: mongoose.Schema.Types.ObjectId, ref: 'VendorProduct' },
      name:     String,
      category: String,
      image:    { type: String, default: '' },
      colors:   { type: [String], default: [] },
      price:    Number,
      qty:      Number,
    },
  ],

  address: {
    name:    { type: String, trim: true },
    phone:   { type: String, trim: true },
    line1:   { type: String, trim: true },
    line2:   { type: String, trim: true, default: '' },
    city:    { type: String, trim: true },
    state:   { type: String, trim: true },
    pincode: { type: String, trim: true },
  },

  subtotal:      Number,
  shipping:      Number,
  total:         Number,
  paymentMethod: { type: String, enum: ['cod', 'online'], default: 'cod' },
  paymentStatus: { type: String, enum: ['pending', 'paid', 'refunded'], default: 'pending' },

  status: {
    type: String,
    enum: ['placed', 'confirmed', 'shipped', 'delivered', 'cancelled'],
    default: 'placed',
  },
  timeline: [{ _id: false, status: String, at: { type: Date, default: Date.now } }],

  createdAt: { type: Date, default: Date.now },
});

module.exports = mongoose.model('VendorOrder', VendorOrderSchema);
