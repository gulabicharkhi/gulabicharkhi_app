const express = require('express');
const mongoose = require('mongoose');
const Product = require('../models/Product');
const Order = require('../models/Order');
const { protect } = require('../middleware/authMiddleware');

const router = express.Router();

const FREE_SHIPPING_ABOVE = 499; // rupees
const SHIPPING_FEE = 49;

const fail = (res, status, message) => res.status(status).json({ success: false, message });
const wrap = (label, fn) => async (req, res) => {
  try {
    await fn(req, res);
  } catch (error) {
    console.error(`${label} error:`, error);
    if (!res.headersSent) fail(res, 500, 'Something went wrong. Try again.');
  }
};

const newOrderNo = () =>
  'GC' + Date.now().toString(36).toUpperCase() + Math.floor(Math.random() * 36 * 36).toString(36).toUpperCase().padStart(2, '0');

const orderOut = (o) => ({
  id: o._id,
  orderNo: o.orderNo,
  items: o.items.map((i) => ({
    id: i.product,
    name: i.name,
    category: i.category,
    kind: i.category,
    image: i.image || '',
    colors: i.colors,
    price: i.price,
    qty: i.qty,
  })),
  address: o.address,
  subtotal: o.subtotal,
  shipping: o.shipping,
  total: o.total,
  paymentMethod: o.paymentMethod,
  paymentStatus: o.paymentStatus,
  status: o.status,
  timeline: o.timeline,
  createdAt: o.createdAt,
});

const validateAddress = (a = {}) => {
  const name = String(a.name || '').trim();
  const phone = String(a.phone || '').replace(/\D/g, '').slice(-10);
  const line1 = String(a.line1 || '').trim();
  const city = String(a.city || '').trim();
  const state = String(a.state || '').trim();
  const pincode = String(a.pincode || '').trim();
  if (name.length < 2) return { error: 'Enter the full name.' };
  if (!/^[6-9]\d{9}$/.test(phone)) return { error: 'Enter a valid 10-digit mobile number.' };
  if (line1.length < 5) return { error: 'Enter the house / street address.' };
  if (city.length < 2) return { error: 'Enter the city.' };
  if (state.length < 2) return { error: 'Enter the state.' };
  if (!/^\d{6}$/.test(pincode)) return { error: 'Enter a valid 6-digit pincode.' };
  return { address: { name, phone, line1, line2: String(a.line2 || '').trim(), city, state, pincode } };
};

// ==================== @POST /api/orders ====================
// { items: [{ productId, qty }], address: {...}, paymentMethod: 'cod' | 'online' }
// Prices are ALWAYS read from the database here - the app's cart prices are never trusted.
router.post('/', protect, wrap('Create order', async (req, res) => {
  const { items, address, paymentMethod } = req.body || {};
  if (!Array.isArray(items) || items.length === 0) return fail(res, 400, 'Your cart is empty.');
  if (items.length > 30) return fail(res, 400, 'Too many different items in one order.');

  const a = validateAddress(address);
  if (a.error) return fail(res, 400, a.error);

  const method = paymentMethod === 'online' ? 'online' : 'cod';

  // Merge duplicates + validate
  const wanted = new Map();
  for (const it of items) {
    if (!mongoose.isValidObjectId(it.productId)) return fail(res, 400, 'Invalid product in the cart.');
    const qty = Math.floor(Number(it.qty));
    if (!(qty >= 1 && qty <= 20)) return fail(res, 400, 'Quantity must be between 1 and 20.');
    wanted.set(String(it.productId), (wanted.get(String(it.productId)) || 0) + qty);
  }

  const products = await Product.find({ _id: { $in: [...wanted.keys()] }, active: true });
  if (products.length !== wanted.size) return fail(res, 400, 'Some products are no longer available. Please refresh your cart.');

  // Reserve stock atomically, roll back if any line fails
  const reserved = [];
  for (const p of products) {
    const qty = wanted.get(String(p._id));
    const r = await Product.updateOne({ _id: p._id, stock: { $gte: qty } }, { $inc: { stock: -qty } });
    if (r.modifiedCount !== 1) {
      for (const x of reserved) await Product.updateOne({ _id: x.id }, { $inc: { stock: x.qty } });
      return fail(res, 409, `"${p.name}" is out of stock or has fewer than ${qty} left.`);
    }
    reserved.push({ id: p._id, qty });
  }

  const lines = products.map((p) => ({
    product: p._id,
    name: p.name,
    category: p.category,
    image: p.image || '',
    colors: p.colors,
    price: p.price,
    qty: wanted.get(String(p._id)),
  }));
  const subtotal = lines.reduce((s, l) => s + l.price * l.qty, 0);
  const shipping = subtotal >= FREE_SHIPPING_ABOVE ? 0 : SHIPPING_FEE;

  let order;
  try {
    order = await Order.create({
      orderNo: newOrderNo(),
      user: req.user._id,
      items: lines,
      address: a.address,
      subtotal,
      shipping,
      total: subtotal + shipping,
      paymentMethod: method,
      // DEMO: no real payment gateway is connected yet. Replace this with a Razorpay/Cashfree
      // verification step before marking an online order as paid.
      paymentStatus: method === 'online' ? 'paid' : 'pending',
      status: 'placed',
      timeline: [{ status: 'placed', at: new Date() }],
    });
  } catch (e) {
    for (const x of reserved) await Product.updateOne({ _id: x.id }, { $inc: { stock: x.qty } });
    throw e;
  }

  res.status(201).json({ success: true, message: 'Order placed!', order: orderOut(order) });
}));

// ==================== @GET /api/orders ====================  (my orders)
router.get('/', protect, wrap('My orders', async (req, res) => {
  const orders = await Order.find({ user: req.user._id }).sort({ createdAt: -1 }).limit(50);
  res.status(200).json({ success: true, orders: orders.map(orderOut) });
}));

// ==================== @GET /api/orders/last-address ====================
router.get('/last-address', protect, wrap('Last address', async (req, res) => {
  const o = await Order.findOne({ user: req.user._id }).sort({ createdAt: -1 }).select('address');
  res.status(200).json({ success: true, address: o ? o.address : null });
}));

// ==================== @GET /api/orders/:id ====================
router.get('/:id', protect, wrap('Order detail', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid id');
  const o = await Order.findOne({ _id: req.params.id, user: req.user._id });
  if (!o) return fail(res, 404, 'Order not found.');
  res.status(200).json({ success: true, order: orderOut(o) });
}));

// ==================== @POST /api/orders/:id/cancel ====================
router.post('/:id/cancel', protect, wrap('Cancel order', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid id');
  const o = await Order.findOne({ _id: req.params.id, user: req.user._id });
  if (!o) return fail(res, 404, 'Order not found.');
  if (!['placed', 'confirmed'].includes(o.status)) return fail(res, 400, 'This order can no longer be cancelled.');

  // atomic status flip so a double tap cannot restore stock twice
  const flipped = await Order.updateOne(
    { _id: o._id, status: { $in: ['placed', 'confirmed'] } },
    {
      $set: { status: 'cancelled', paymentStatus: o.paymentStatus === 'paid' ? 'refunded' : o.paymentStatus },
      $push: { timeline: { status: 'cancelled', at: new Date() } },
    }
  );
  if (flipped.modifiedCount !== 1) return fail(res, 409, 'This order was already updated.');
  for (const i of o.items) await Product.updateOne({ _id: i.product }, { $inc: { stock: i.qty } });

  const fresh = await Order.findById(o._id);
  res.status(200).json({ success: true, message: 'Order cancelled.', order: orderOut(fresh) });
}));

module.exports = router;
