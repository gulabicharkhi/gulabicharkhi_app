import '../services/app_settings.dart';

/// Usage:  Text('Home'.tr)      -> translated into the selected language.
/// If a translation is missing it falls back to the English text.
///
/// To translate any new text, just add one entry below:
///   'English text': {'ur': '...', 'bn': '...', 'ar': '...', 'id': '...', 'pt': '...', 'es': '...', 'zh': '...'},
extension AppTr on String {
  String get tr {
    final lang = AppSettings.instance.lang;
    if (lang == 'en') return this;
    return _t[this]?[lang] ?? this;
  }
}

const Map<String, Map<String, String>> _t = {
  // ── Header / common ──
  'Kite Battle Arena': {'ur': 'کائٹ بیٹل ارینا', 'bn': 'কাইট ব্যাটেল অ্যারেনা', 'ar': 'ساحة معركة الطائرات الورقية', 'id': 'Arena Pertarungan Layang-layang', 'pt': 'Arena de Batalha de Pipas', 'es': 'Arena de Batalla de Cometas', 'zh': '风筝对战场'},
  'Search matches, teams, venues...': {'ur': 'میچ، ٹیمیں، مقامات تلاش کریں...', 'bn': 'ম্যাচ, দল, ভেন্যু খুঁজুন...', 'ar': 'ابحث عن المباريات والفرق والأماكن...', 'id': 'Cari pertandingan, tim, lokasi...', 'pt': 'Buscar partidas, times, locais...', 'es': 'Buscar partidos, equipos, sedes...', 'zh': '搜索比赛、队伍、场地...'},
  'Search': {'ur': 'تلاش', 'bn': 'অনুসন্ধান', 'ar': 'بحث', 'id': 'Cari', 'pt': 'Buscar', 'es': 'Buscar', 'zh': '搜索'},
  'Language': {'ur': 'زبان', 'bn': 'ভাষা', 'ar': 'اللغة', 'id': 'Bahasa', 'pt': 'Idioma', 'es': 'Idioma', 'zh': '语言'},
  'Dark mode': {'ur': 'ڈارک موڈ', 'bn': 'ডার্ক মোড', 'ar': 'الوضع الداكن', 'id': 'Mode gelap', 'pt': 'Modo escuro', 'es': 'Modo oscuro', 'zh': '深色模式'},
  'Light mode': {'ur': 'لائٹ موڈ', 'bn': 'লাইট মোড', 'ar': 'الوضع الفاتح', 'id': 'Mode terang', 'pt': 'Modo claro', 'es': 'Modo claro', 'zh': '浅色模式'},
  'Weather': {'ur': 'موسم', 'bn': 'আবহাওয়া', 'ar': 'الطقس', 'id': 'Cuaca', 'pt': 'Clima', 'es': 'Clima', 'zh': '天气'},
  'Retry': {'ur': 'دوبارہ کوشش کریں', 'bn': 'আবার চেষ্টা করুন', 'ar': 'إعادة المحاولة', 'id': 'Coba lagi', 'pt': 'Tentar novamente', 'es': 'Reintentar', 'zh': '重试'},
  'View All →': {'ur': 'سب دیکھیں ←', 'bn': 'সব দেখুন →', 'ar': 'عرض الكل ←', 'id': 'Lihat Semua →', 'pt': 'Ver tudo →', 'es': 'Ver todo →', 'zh': '查看全部 →'},

  // ── Bottom nav ──
  'Home': {'ur': 'ہوم', 'bn': 'হোম', 'ar': 'الرئيسية', 'id': 'Beranda', 'pt': 'Início', 'es': 'Inicio', 'zh': '首页'},
  'Team': {'ur': 'ٹیم', 'bn': 'দল', 'ar': 'الفريق', 'id': 'Tim', 'pt': 'Time', 'es': 'Equipo', 'zh': '队伍'},
  'Matches': {'ur': 'میچز', 'bn': 'ম্যাচ', 'ar': 'المباريات', 'id': 'Pertandingan', 'pt': 'Partidas', 'es': 'Partidos', 'zh': '比赛'},
  'Shop': {'ur': 'دکان', 'bn': 'শপ', 'ar': 'المتجر', 'id': 'Toko', 'pt': 'Loja', 'es': 'Tienda', 'zh': '商店'},
  'Associations': {'ur': 'ایسوسی ایشنز', 'bn': 'অ্যাসোসিয়েশন', 'ar': 'الجمعيات', 'id': 'Asosiasi', 'pt': 'Associações', 'es': 'Asociaciones', 'zh': '协会'},

  // ── Player card ──
  'Good morning': {'ur': 'صبح بخیر', 'bn': 'শুভ সকাল', 'ar': 'صباح الخير', 'id': 'Selamat pagi', 'pt': 'Bom dia', 'es': 'Buenos días', 'zh': '早上好'},
  'Good afternoon': {'ur': 'دوپہر بخیر', 'bn': 'শুভ অপরাহ্ন', 'ar': 'طاب يومك', 'id': 'Selamat siang', 'pt': 'Boa tarde', 'es': 'Buenas tardes', 'zh': '下午好'},
  'Good evening': {'ur': 'شام بخیر', 'bn': 'শুভ সন্ধ্যা', 'ar': 'مساء الخير', 'id': 'Selamat malam', 'pt': 'Boa noite', 'es': 'Buenas noches', 'zh': '晚上好'},
  'Player': {'ur': 'کھلاڑی', 'bn': 'খেলোয়াড়', 'ar': 'لاعب', 'id': 'Pemain', 'pt': 'Jogador', 'es': 'Jugador', 'zh': '玩家'},
  'You are not in a team yet — create or join one': {'ur': 'آپ ابھی کسی ٹیم میں نہیں ہیں — بنائیں یا شامل ہوں', 'bn': 'আপনি এখনো কোনো দলে নেই — তৈরি করুন বা যোগ দিন', 'ar': 'لست في فريق بعد — أنشئ فريقًا أو انضم إلى واحد', 'id': 'Kamu belum punya tim — buat atau bergabung', 'pt': 'Você ainda não está em um time — crie ou entre em um', 'es': 'Aún no estás en un equipo — crea o únete a uno', 'zh': '你还没有加入队伍——创建或加入一个'},
  'Wins': {'ur': 'جیت', 'bn': 'জয়', 'ar': 'انتصارات', 'id': 'Menang', 'pt': 'Vitórias', 'es': 'Victorias', 'zh': '胜场'},
  'Cuts': {'ur': 'کٹس', 'bn': 'কাট', 'ar': 'القطع', 'id': 'Potongan', 'pt': 'Cortes', 'es': 'Cortes', 'zh': '割线'},
  'Rank': {'ur': 'رینک', 'bn': 'র‍্যাংক', 'ar': 'الترتيب', 'id': 'Peringkat', 'pt': 'Ranking', 'es': 'Rango', 'zh': '排名'},
  'Win rate': {'ur': 'جیت کی شرح', 'bn': 'জয়ের হার', 'ar': 'نسبة الفوز', 'id': 'Rasio menang', 'pt': 'Taxa de vitória', 'es': 'Tasa de victorias', 'zh': '胜率'},

  // ── Home sections ──
  'Matches near you': {'ur': 'آپ کے قریب میچز', 'bn': 'আপনার কাছের ম্যাচ', 'ar': 'مباريات بالقرب منك', 'id': 'Pertandingan di dekatmu', 'pt': 'Partidas perto de você', 'es': 'Partidos cerca de ti', 'zh': '附近的比赛'},
  'Loading...': {'ur': 'لوڈ ہو رہا ہے...', 'bn': 'লোড হচ্ছে...', 'ar': 'جارٍ التحميل...', 'id': 'Memuat...', 'pt': 'Carregando...', 'es': 'Cargando...', 'zh': '加载中...'},
  'No matches found': {'ur': 'کوئی میچ نہیں ملا', 'bn': 'কোনো ম্যাচ পাওয়া যায়নি', 'ar': 'لم يتم العثور على مباريات', 'id': 'Tidak ada pertandingan', 'pt': 'Nenhuma partida encontrada', 'es': 'No se encontraron partidos', 'zh': '未找到比赛'},
  'Kite Shop': {'ur': 'کائٹ شاپ', 'bn': 'কাইট শপ', 'ar': 'متجر الطائرات الورقية', 'id': 'Toko Layang-layang', 'pt': 'Loja de Pipas', 'es': 'Tienda de Cometas', 'zh': '风筝商店'},
  'Gear up for the season': {'ur': 'سیزن کے لیے تیار ہو جائیں', 'bn': 'মৌসুমের জন্য প্রস্তুত হন', 'ar': 'استعد للموسم', 'id': 'Siapkan perlengkapan musim ini', 'pt': 'Prepare-se para a temporada', 'es': 'Prepárate para la temporada', 'zh': '为新赛季做好准备'},
  'SEASON SALE': {'ur': 'سیزن سیل', 'bn': 'সিজন সেল', 'ar': 'تخفيضات الموسم', 'id': 'OBRAL MUSIM', 'pt': 'LIQUIDAÇÃO DA TEMPORADA', 'es': 'REBAJAS DE TEMPORADA', 'zh': '季节大促'},
  'Shop now': {'ur': 'ابھی خریدیں', 'bn': 'এখনই কিনুন', 'ar': 'تسوق الآن', 'id': 'Belanja sekarang', 'pt': 'Comprar agora', 'es': 'Comprar ahora', 'zh': '立即购买'},
  'No products yet': {'ur': 'ابھی کوئی پروڈکٹ نہیں', 'bn': 'এখনো কোনো পণ্য নেই', 'ar': 'لا توجد منتجات بعد', 'id': 'Belum ada produk', 'pt': 'Nenhum produto ainda', 'es': 'Aún no hay productos', 'zh': '暂无商品'},
  'Kite Blog': {'ur': 'کائٹ بلاگ', 'bn': 'কাইট ব্লগ', 'ar': 'مدونة الطائرات الورقية', 'id': 'Blog Layang-layang', 'pt': 'Blog de Pipas', 'es': 'Blog de Cometas', 'zh': '风筝博客'},
  'Tips, tricks & kite culture': {'ur': 'ٹپس، ٹرکس اور کائٹ کلچر', 'bn': 'টিপস, ট্রিকস ও কাইট সংস্কৃতি', 'ar': 'نصائح وحيل وثقافة الطائرات الورقية', 'id': 'Tips, trik & budaya layang-layang', 'pt': 'Dicas, truques e cultura de pipas', 'es': 'Consejos, trucos y cultura cometera', 'zh': '技巧与风筝文化'},
  'No posts yet': {'ur': 'ابھی کوئی پوسٹ نہیں', 'bn': 'এখনো কোনো পোস্ট নেই', 'ar': 'لا توجد منشورات بعد', 'id': 'Belum ada postingan', 'pt': 'Nenhuma postagem ainda', 'es': 'Aún no hay publicaciones', 'zh': '暂无文章'},

  // ── More menu ──
  'Menu': {'ur': 'مینو', 'bn': 'মেনু', 'ar': 'القائمة', 'id': 'Menu', 'pt': 'Menu', 'es': 'Menú', 'zh': '菜单'},
  'All pages of Gulabi Charkhi': {'ur': 'گلابی چرخی کے تمام صفحات', 'bn': 'গুলাবি চরখির সব পৃষ্ঠা', 'ar': 'جميع صفحات غولابي تشارخي', 'id': 'Semua halaman Gulabi Charkhi', 'pt': 'Todas as páginas do Gulabi Charkhi', 'es': 'Todas las páginas de Gulabi Charkhi', 'zh': 'Gulabi Charkhi 所有页面'},
  'PLAY': {'ur': 'کھیلیں', 'bn': 'খেলুন', 'ar': 'العب', 'id': 'MAIN', 'pt': 'JOGAR', 'es': 'JUGAR', 'zh': '游戏'},
  'COMMUNITY': {'ur': 'کمیونٹی', 'bn': 'কমিউনিটি', 'ar': 'المجتمع', 'id': 'KOMUNITAS', 'pt': 'COMUNIDADE', 'es': 'COMUNIDAD', 'zh': '社区'},
  'HELP & INFO': {'ur': 'مدد اور معلومات', 'bn': 'সাহায্য ও তথ্য', 'ar': 'المساعدة والمعلومات', 'id': 'BANTUAN & INFO', 'pt': 'AJUDA E INFO', 'es': 'AYUDA E INFO', 'zh': '帮助与信息'},
  'Tournaments': {'ur': 'ٹورنامنٹس', 'bn': 'টুর্নামেন্ট', 'ar': 'البطولات', 'id': 'Turnamen', 'pt': 'Torneios', 'es': 'Torneos', 'zh': '锦标赛'},
  'Notices, registration & scores': {'ur': 'نوٹسز، رجسٹریشن اور اسکور', 'bn': 'নোটিস, নিবন্ধন ও স্কোর', 'ar': 'الإشعارات والتسجيل والنتائج', 'id': 'Pengumuman, pendaftaran & skor', 'pt': 'Avisos, inscrição e pontuação', 'es': 'Avisos, registro y puntuaciones', 'zh': '通知、报名与比分'},
  'Score Center': {'ur': 'اسکور سینٹر', 'bn': 'স্কোর সেন্টার', 'ar': 'مركز النتائج', 'id': 'Pusat Skor', 'pt': 'Central de Pontuação', 'es': 'Centro de Puntuación', 'zh': '比分中心'},
  'Screenshots': {'ur': 'اسکرین شاٹس', 'bn': 'স্ক্রিনশট', 'ar': 'لقطات الشاشة', 'id': 'Tangkapan Layar', 'pt': 'Capturas de tela', 'es': 'Capturas de pantalla', 'zh': '截图'},
  'Direct Messages': {'ur': 'براہ راست پیغامات', 'bn': 'সরাসরি বার্তা', 'ar': 'الرسائل المباشرة', 'id': 'Pesan Langsung', 'pt': 'Mensagens Diretas', 'es': 'Mensajes Directos', 'zh': '私信'},
  'Community & Events': {'ur': 'کمیونٹی اور ایونٹس', 'bn': 'কমিউনিটি ও ইভেন্ট', 'ar': 'المجتمع والفعاليات', 'id': 'Komunitas & Acara', 'pt': 'Comunidade e Eventos', 'es': 'Comunidad y Eventos', 'zh': '社区与活动'},
  'Streaming': {'ur': 'اسٹریمنگ', 'bn': 'স্ট্রিমিং', 'ar': 'البث المباشر', 'id': 'Streaming', 'pt': 'Transmissão', 'es': 'Transmisión', 'zh': '直播'},
  'Getting Started': {'ur': 'شروعات', 'bn': 'শুরু করুন', 'ar': 'البدء', 'id': 'Memulai', 'pt': 'Primeiros passos', 'es': 'Primeros pasos', 'zh': '快速入门'},
  'Rules & Regulations': {'ur': 'قواعد و ضوابط', 'bn': 'নিয়ম ও বিধি', 'ar': 'القواعد واللوائح', 'id': 'Aturan & Regulasi', 'pt': 'Regras e Regulamentos', 'es': 'Reglas y Regulaciones', 'zh': '规则与规定'},
  'Kite Scoring Rules': {'ur': 'کائٹ اسکورنگ قواعد', 'bn': 'কাইট স্কোরিং নিয়ম', 'ar': 'قواعد تسجيل النقاط', 'id': 'Aturan Skor Layang-layang', 'pt': 'Regras de Pontuação', 'es': 'Reglas de Puntuación', 'zh': '计分规则'},
  'Product Insurance': {'ur': 'پروڈکٹ انشورنس', 'bn': 'পণ্য বিমা', 'ar': 'تأمين المنتجات', 'id': 'Asuransi Produk', 'pt': 'Seguro de Produtos', 'es': 'Seguro de Productos', 'zh': '产品保险'},
};
