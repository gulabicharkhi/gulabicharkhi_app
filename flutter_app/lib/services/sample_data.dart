/// Demo products + blog posts.
/// The app shows these when the backend returns an empty list (or an error),
/// so the Home / Shop / Blog sections never look empty.
/// Images are drawn by SmartImage (kite / manjha art) because no `image` URL is given.
/// To use a real photo, add an `'image': 'https://...'` to any item.
class SampleData {
  static List<Map<String, dynamic>> products({String category = 'all'}) {
    const list = _products;
    if (category == 'all') return list;
    return list.where((p) => p['category'] == category).toList();
  }

  static List<Map<String, dynamic>> posts() => _posts;

  static const List<Map<String, dynamic>> _products = [
    {
      'id': 'sample-p1',
      'name': 'Gulabi Pro Manjha 9 Cord',
      'category': 'manjha',
      'kind': 'manjha',
      'price': 349,
      'mrp': 499,
      'rating': 4.8,
      'reviews': 212,
      'tag': 'BEST SELLER',
      'colors': ['#DD7BDF', '#B3BFFF'],
    },
    {
      'id': 'sample-p2',
      'name': 'Pink Fighter Kite (Pack of 10)',
      'category': 'kites',
      'kind': 'kites',
      'price': 199,
      'mrp': 280,
      'rating': 4.6,
      'reviews': 148,
      'tag': 'NEW',
      'colors': ['#DD7BDF', '#B3BFFF'],
    },
    {
      'id': 'sample-p3',
      'name': 'Battle Starter Kit',
      'category': 'kits',
      'kind': 'kits',
      'price': 799,
      'mrp': 1099,
      'rating': 4.7,
      'reviews': 96,
      'tag': 'COMBO',
      'colors': ['#F59E0B', '#DD7BDF'],
    },
    {
      'id': 'sample-p4',
      'name': 'Anti-Cut Finger Guard Set',
      'category': 'accessories',
      'kind': 'accessories',
      'price': 129,
      'mrp': 180,
      'rating': 4.4,
      'reviews': 301,
      'tag': '',
      'colors': ['#10B981', '#0E8FA8'],
    },
    {
      'id': 'sample-p5',
      'name': 'Jaipur Special Tiranga Kite',
      'category': 'kites',
      'kind': 'kites',
      'price': 249,
      'mrp': 249,
      'rating': 4.5,
      'reviews': 74,
      'tag': '',
      'colors': ['#F97316', '#16A34A'],
    },
    {
      'id': 'sample-p6',
      'name': 'Heavy Duty Charkhi (Spool)',
      'category': 'accessories',
      'kind': 'accessories',
      'price': 449,
      'mrp': 599,
      'rating': 4.9,
      'reviews': 58,
      'tag': 'TOP RATED',
      'colors': ['#B3BFFF', '#B3BFFF'],
    },
  ];

  static const List<Map<String, dynamic>> _posts = [
    {
      'id': 'sample-b1',
      'title': 'How to choose the perfect manjha for kite battles',
      'category': 'Tips',
      'kind': 'manjha',
      'author': 'Gulabi Charkhi Team',
      'readMins': 4,
      'colors': ['#DD7BDF', '#B3BFFF'],
      'excerpt': 'Not all manjha is equal. Here is how to pick the right thread for your style and the wind.',
      'content':
          'Choosing the right manjha is half the battle. Thicker cords are stronger but heavier, so they pull your kite down in light wind. Thin cords react faster and are perfect for quick cuts.\n\n'
          'Check the coating. A smooth, even coating means a clean cut and less damage to your fingers. Rough coating wears out quickly and can snap when you least expect it.\n\n'
          'Match the thread with the wind: for light wind use a thin 3-6 cord, for medium wind a 9 cord, and for strong wind go for a heavy 12 cord. Always keep an extra spool ready for the final rounds.\n\n'
          'Finally, protect your hands. Use finger guards or tape, and never wrap the thread around your palm.',
    },
    {
      'id': 'sample-b2',
      'title': '5 tricks to cut your opponent\'s kite faster',
      'category': 'Battle',
      'kind': 'kites',
      'author': 'Coach Rohit',
      'readMins': 3,
      'colors': ['#DD7BDF', '#B3BFFF'],
      'excerpt': 'Simple, practical moves that every Gulabi Charkhi captain should know.',
      'content':
          'Trick one: get height first. A kite above your opponent has the advantage, because the thread slides down onto theirs.\n\n'
          'Trick two: use quick tugs, not long pulls. A short, sharp tug creates friction exactly where the threads cross.\n\n'
          'Trick three: read the wind. When the wind drops, let out thread. When it rises, hold tight and keep your kite steady.\n\n'
          'Trick four: stay calm. Most cuts are lost by panic, not by weak thread.\n\n'
          'Trick five: practice with your team. Battles on the app are scored by cuts, so train together before the match.',
    },
    {
      'id': 'sample-b3',
      'title': 'Kite flying safety: protect yourself and the birds',
      'category': 'Safety',
      'kind': 'tips',
      'author': 'Gulabi Charkhi Team',
      'readMins': 3,
      'colors': ['#10B981', '#0E8FA8'],
      'excerpt': 'Fly smart. A few simple rules keep every battle safe and fun.',
      'content':
          'Always fly from an open terrace or ground, away from electric wires and busy roads. Never run backwards while looking up.\n\n'
          'Use cotton manjha and avoid metal or glass-coated thread that can hurt people, animals and birds.\n\n'
          'Avoid flying early morning and late evening when birds are most active. If a bird gets tangled, gently help it free and call a local animal rescue.\n\n'
          'Keep children supervised and teach them to keep a safe distance from the spool.',
    },
    {
      'id': 'sample-b4',
      'title': 'Makar Sankranti and Uttarayan: the story of the festival',
      'category': 'Culture',
      'kind': 'season',
      'author': 'Gulabi Charkhi Team',
      'readMins': 5,
      'colors': ['#F59E0B', '#DD7BDF'],
      'excerpt': 'Why the sky fills with colour every January and how the tradition began.',
      'content':
          'Every January the sky across India turns into a canvas of colour. Kite flying marks the sun beginning its journey northward, a festival known as Makar Sankranti, Uttarayan or Pongal depending on where you are.\n\n'
          'In Jaipur and Ahmedabad entire families climb to their rooftops with music, food and friendly rivalry. Til-gud sweets are shared, and the cry of "Wo kata!" echoes after every cut.\n\n'
          'Gulabi Charkhi brings that spirit online: form a team, challenge another squad and keep the tradition alive all year round.',
    },
  ];
}
