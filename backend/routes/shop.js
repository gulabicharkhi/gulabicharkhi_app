const express = require('express');
const mongoose = require('mongoose');
const Product = require('../models/Product');
const Post = require('../models/Post');
const { protect } = require('../middleware/authMiddleware');

const router = express.Router();

const fail = (res, status, message) => res.status(status).json({ success: false, message });
const wrap = (label, fn) => async (req, res) => {
  try {
    await fn(req, res);
  } catch (error) {
    console.error(`${label} error:`, error);
    if (!res.headersSent) fail(res, 500, 'Something went wrong. Try again.');
  }
};

// ------------------------------------------------------------------
// First-run starter data (only inserted when the collection is EMPTY).
// After that, edit / add products & posts directly in MongoDB.
// Put a real photo URL in `image` to show a photo instead of the illustration.
// ------------------------------------------------------------------
const SEED_PRODUCTS = [
  { name: 'Gulabi Manjha 200m', category: 'manjha', price: 149, mrp: 199, tag: 'Best Seller', rating: 4.7, reviews: 312, featured: true,
    colors: ['#E93D95', '#F472B6'], description: 'Smooth, strong cotton manjha with a pink finish. Good balance of strength and feel for everyday battles.' },
  { name: 'Cotton Manjha Reel 500m', category: 'manjha', price: 349, mrp: 449, tag: 'Value', rating: 4.5, reviews: 164, featured: false,
    colors: ['#7C3AED', '#C084FC'], description: 'A full 500m reel of cotton manjha. Lasts the whole match day.' },
  { name: 'Pro Kite Kit', category: 'kits', price: 899, mrp: 1199, tag: 'New', rating: 4.8, reviews: 96, featured: true,
    colors: ['#A64CF5', '#E93D95'], description: 'Everything for a full session: 10 fighter kites, a charkhi and a 200m manjha spool.' },
  { name: 'Beginner Kite Kit', category: 'kits', price: 499, mrp: 649, tag: '', rating: 4.4, reviews: 71, featured: false,
    colors: ['#0EA5E9', '#6366F1'], description: 'Starter pack with 5 kites, a small spool and a finger guard. Great for first-time flyers.' },
  { name: 'Fighter Kite 24"', category: 'kites', price: 59, mrp: 79, tag: 'Popular', rating: 4.6, reviews: 540, featured: true,
    colors: ['#059669', '#34D399'], description: 'Light, stable 24-inch fighter kite with a strong bamboo frame.' },
  { name: 'Tiranga Kites (Pack of 10)', category: 'kites', price: 199, mrp: 299, tag: '', rating: 4.3, reviews: 88, featured: true,
    colors: ['#F59E0B', '#EF4444'], description: 'Ten tricolour kites. Bright and easy to spot in the sky.' },
  { name: 'Patang Fighter Pack (25)', category: 'kites', price: 449, mrp: 599, tag: 'Team Pack', rating: 4.5, reviews: 52, featured: false,
    colors: ['#EC4899', '#8B5CF6'], description: 'A 25-kite team pack for match day.' },
  { name: 'Finger Guard Set', category: 'accessories', price: 99, mrp: 149, tag: 'Safety', rating: 4.6, reviews: 203, featured: true,
    colors: ['#14B8A6', '#3B82F6'], description: 'Soft finger guards that protect your fingers while pulling the string.' },
  { name: 'Wooden Charkhi (Firki)', category: 'accessories', price: 349, mrp: 449, tag: '', rating: 4.7, reviews: 119, featured: true,
    colors: ['#B45309', '#F59E0B'], description: 'Hand-finished wooden charkhi with a smooth spin.' },
];

const SEED_POSTS = [
  { title: 'Top 5 Kite Fighting Tips for Beginners', category: 'Tips', kind: 'kites', readMins: 4,
    colors: ['#E93D95', '#A64CF5'], excerpt: 'Master the basics of kite battle before your first match.',
    content: 'Start with the wind. Before you launch, check which way the wind is blowing and stand with it at your back. A steady breeze is easier to work with than gusts.\n\nKeep your string tension even. Pull in short, quick moves instead of one long tug, and let the kite settle between moves so you stay in control.\n\nWatch your opponent, not only your own kite. The best flyers read the other kite\'s angle and speed, and wait for a clean chance to cross.\n\nPractise with a friend before match day, and always wear finger guards. A few relaxed practice sessions teach more than any tip.' },
  { title: 'Manjha Types: Which One Should You Use?', category: 'Gear', kind: 'manjha', readMins: 5,
    colors: ['#7C3AED', '#C084FC'], excerpt: 'Cotton vs synthetic — what to pick and what to avoid.',
    content: 'Plain cotton manjha is the safest and most widely accepted choice. It is smooth in the hand, easy to control and is what most associations allow in sanctioned matches.\n\nSynthetic and nylon string can be stronger, but the sharp, plastic "Chinese manja" is banned in India because it seriously injures birds and people on the road. Please do not use it.\n\nCheck your association\'s rule book before the match. Use the same string type as your opponent so the contest stays fair, and keep a spare spool ready.' },
  { title: 'Kite Season in Rajasthan', category: 'Culture', kind: 'kits', readMins: 3,
    colors: ['#059669', '#34D399'], excerpt: 'When and where to fly this year.',
    content: 'Rajasthan\'s kite season peaks around Makar Sankranti in mid-January, when rooftops in Jaipur fill with kites from morning until night.\n\nLocal associations run friendly and sanctioned tournaments across the season. Check the Associations tab for dates, venues and registration.\n\nPlan your day: start early, carry water and sun protection, and keep a safe distance from roads and power lines.' },
  { title: 'How to Pick the Right Kite for the Wind', category: 'Tips', kind: 'kites', readMins: 3,
    colors: ['#F59E0B', '#EF4444'], excerpt: 'Light wind, strong wind — the right kite for each.',
    content: 'In light wind, choose a lighter kite with thinner spars so it lifts easily. Heavier kites will struggle to climb.\n\nIn strong wind, go for a sturdier frame and a slightly heavier paper or film so the kite does not tear or spin out of control.\n\nCarry two or three types to every match, and swap quickly when the wind changes.' },
];

let seeding = null;
const ensureSeed = () => {
  if (!seeding) {
    seeding = (async () => {
      if ((await Product.estimatedDocumentCount()) === 0) await Product.insertMany(SEED_PRODUCTS);
      if ((await Post.estimatedDocumentCount()) === 0) {
        const now = Date.now();
        await Post.insertMany(SEED_POSTS.map((p, i) => ({ ...p, publishedAt: new Date(now - i * 2 * 24 * 3600 * 1000) })));
      }
    })().catch((e) => { console.error('Shop seed error:', e); seeding = null; });
  }
  return seeding;
};

const productOut = (p) => ({
  id: p._id,
  name: p.name,
  category: p.category,
  kind: p.category,
  price: p.price,
  mrp: p.mrp || 0,
  tag: p.tag || '',
  rating: p.rating || 0,
  reviews: p.reviews || 0,
  stock: p.stock,
  description: p.description || '',
  image: p.image || '',
  colors: p.colors,
  featured: !!p.featured,
});

const postOut = (p, withContent) => ({
  id: p._id,
  title: p.title,
  excerpt: p.excerpt || '',
  ...(withContent ? { content: p.content || '' } : {}),
  category: p.category,
  author: p.author,
  readMins: p.readMins,
  image: p.image || '',
  kind: p.kind || 'kites',
  colors: p.colors,
  publishedAt: p.publishedAt,
});

// ==================== @GET /api/shop/products ====================
// ?category=manjha|kites|kits|accessories  &featured=1  &limit=24
router.get('/products', protect, wrap('Products', async (req, res) => {
  await ensureSeed();
  const q = { active: true };
  if (req.query.category && req.query.category !== 'all') q.category = String(req.query.category);
  if (req.query.featured === '1') q.featured = true;
  const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 24, 1), 100);

  const products = await Product.find(q).sort({ featured: -1, createdAt: -1 }).limit(limit);
  res.status(200).json({ success: true, products: products.map(productOut) });
}));

// ==================== @GET /api/shop/products/:id ====================
router.get('/products/:id', protect, wrap('Product detail', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid id');
  const p = await Product.findOne({ _id: req.params.id, active: true });
  if (!p) return fail(res, 404, 'Product not found.');
  res.status(200).json({ success: true, product: productOut(p) });
}));

// ==================== @GET /api/shop/posts ====================
router.get('/posts', protect, wrap('Posts', async (req, res) => {
  await ensureSeed();
  const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 20, 1), 50);
  const posts = await Post.find({ active: true }).select('-content').sort({ publishedAt: -1 }).limit(limit);
  res.status(200).json({ success: true, posts: posts.map((p) => postOut(p, false)) });
}));

// ==================== @GET /api/shop/posts/:id ====================
router.get('/posts/:id', protect, wrap('Post detail', async (req, res) => {
  if (!mongoose.isValidObjectId(req.params.id)) return fail(res, 400, 'Invalid id');
  const p = await Post.findOne({ _id: req.params.id, active: true });
  if (!p) return fail(res, 404, 'Post not found.');
  res.status(200).json({ success: true, post: postOut(p, true) });
}));

module.exports = router;
