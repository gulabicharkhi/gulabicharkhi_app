const mongoose = require('mongoose');

// Shop order (Cart > Checkout > Order placed). Item prices are a SNAPSHOT taken on the server at order time.
const OrderSchema = new mongoose.Schema({
  orderNo: { type: String, unique: true, index: true },
  user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },

  items: [
    {
      _id: false,
      product: { type: mongoose.Schema.Types.ObjectId, ref: 'Product' },
      name: String,
      category: String,
      image: { type: String, default: '' },
      colors: { type: [String], default: [] },
      price: Number,
      qty: Number,
    },
  ],

  address: {
    name: { type: String, trim: true },
    phone: { type: String, trim: true },
    line1: { type: String, trim: true },
    line2: { type: String, trim: true, default: '' },
    city: { type: String, trim: true },
    state: { type: String, trim: true },
    pincode: { type: String, trim: true },
  },

  subtotal: Number,
  shipping: Number,
  pointsUsed: { type: Number, default: 0 },   // referral points redeemed on this order
  discount:   { type: Number, default: 0 },   // Rs off (= pointsUsed)
  total: Number,                              // subtotal + shipping - discount

  paymentMethod: { type: String, enum: ['cod', 'online'], default: 'cod' },
  paymentStatus: { type: String, enum: ['pending', 'paid', 'refunded'], default: 'pending' },

  status: {
    type: String,
    enum: ['placed', 'confirmed', 'shipped', 'delivered', 'cancelled'],
    default: 'placed',
  },
  // Timeline: [{ status, at }]
  timeline: [{ _id: false, status: String, at: { type: Date, default: Date.now } }],

  createdAt: { type: Date, default: Date.now },
});

module.exports = mongoose.model('Order', OrderSchema);
