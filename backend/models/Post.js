const mongoose = require('mongoose');

// Blog post (Home > Kite Blog)
const PostSchema = new mongoose.Schema({
  title:       { type: String, required: true, trim: true, maxlength: 160 },
  excerpt:     { type: String, trim: true, default: '' },
  content:     { type: String, default: '' },          // paragraphs separated by a blank line
  category:    { type: String, trim: true, default: 'Tips' },
  author:      { type: String, trim: true, default: 'Gulabi Charkhi' },
  readMins:    { type: Number, default: 3 },
  image:       { type: String, default: '' },          // photo URL; empty -> illustration
  kind:        { type: String, default: 'kites' },     // illustration type
  colors:      { type: [String], default: ['#E93D95', '#A64CF5'] },
  active:      { type: Boolean, default: true },
  publishedAt: { type: Date, default: Date.now },
});

module.exports = mongoose.model('Post', PostSchema);
