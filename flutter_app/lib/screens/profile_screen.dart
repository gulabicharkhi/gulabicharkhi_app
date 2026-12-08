import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../utils/app_theme.dart';
import '../services/auth_service.dart';

/// Profile screen - as per the screenshot:
/// - Gradient header with profile photo (camera button)
/// - Welcome banner (first time)
/// - Player name, Location, Date of birth, Email, Mobile
/// - Update button
/// - Active sessions section
class ProfileScreen extends StatefulWidget {
  final VoidCallback? onLogout;
  const ProfileScreen({super.key, this.onLogout});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _pink = Color(0xFFDD7BDF);
  static const _purple = Color(0xFFB3BFFF);
  static Color get _bg => AppPal.pageBg;
  static Color get _cardBg => AppPal.card;

  Map<String, dynamic>? _user;
  List<Map<String, dynamic>> _sessions = [];
  // Player performance (live from approved bouts)
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _recentBouts = [];
  bool _loading = true;
  bool _saving = false;
  bool _uploadingPhoto = false;
  String? _error;
  bool _isFirstTime = false;

  final _nameCtr = TextEditingController();
  final _locationCtr = TextEditingController();
  final _dobCtr = TextEditingController();
  final _emailCtr = TextEditingController();
  final _phoneCtr = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtr.dispose();
    _locationCtr.dispose();
    _dobCtr.dispose();
    _emailCtr.dispose();
    _phoneCtr.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    final res = await AuthService.getProfile();
    if (!mounted) return;
    if (res['success'] != true) {
      // Fallback to local
      final local = await AuthService.getCurrentUser();
      if (!mounted) return;
      if (local != null) {
        _populate(local);
        setState(() { _loading = false; });
      } else {
        setState(() { _error = res['message']?.toString(); _loading = false; });
      }
      return;
    }
    final user = Map<String, dynamic>.from(res['user'] as Map);
    _populate(user);
    // Check if first time (no location set)
    _isFirstTime = (user['city'] ?? '').toString().isEmpty ||
        (user['playerName'] ?? user['name'] ?? '').toString().isEmpty;
    // Load sessions
    final sessRes = await AuthService.getSessions();
    if (mounted && sessRes['success'] == true) {
      _sessions = (sessRes['sessions'] as List? ?? [])
          .map((s) => Map<String, dynamic>.from(s as Map))
          .toList();
    }
    // Player stats + recent bouts
    final perf = await AuthService.getPerformance();
    if (mounted && perf['success'] == true) {
      _stats = perf['stats'] is Map ? Map<String, dynamic>.from(perf['stats'] as Map) : {};
      _recentBouts = (perf['recentBouts'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (!mounted) return;
    setState(() { _loading = false; });
  }

  void _populate(Map<String, dynamic> user) {
    _user = user;
    _nameCtr.text = (user['playerName'] ?? user['name'] ?? '').toString();
    _locationCtr.text = (user['location'] ?? user['city'] ?? '').toString();
    final dob = user['dateOfBirth'];
    if (dob != null) {
      try {
        final d = DateTime.parse(dob.toString());
        _dobCtr.text =
            '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      } catch (_) {
        _dobCtr.text = '';
      }
    } else {
      _dobCtr.text = '';
    }
    _emailCtr.text = (user['email'] ?? '').toString();
    _phoneCtr.text = (user['phone'] ?? '').toString();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameCtr.text.trim();
    final location = _locationCtr.text.trim();
    if (name.isEmpty) {
      AppUi.snack(context, 'Player name is required', error: true);
      return;
    }
    if (location.isEmpty) {
      AppUi.snack(context, 'Location is required', error: true);
      return;
    }
    setState(() => _saving = true);
    final res = await AuthService.updateProfile(
      playerName: name,
      location: location,
      phone: _phoneCtr.text.trim(),
      dateOfBirth: _dobCtr.text.trim().isEmpty ? null : _dobCtr.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res['success'] == true) {
      AppUi.snack(context, res['message']?.toString() ?? 'Profile updated!');
      _isFirstTime = false;
      if (res['user'] != null) _populate(Map<String, dynamic>.from(res['user'] as Map));
    } else {
      AppUi.snack(context, res['message']?.toString() ?? 'Could not update profile', error: true);
    }
  }

  // Photo options: gallery / camera / remove
  Future<void> _showPhotoOptions() async {
    if (_uploadingPhoto) return;
    final hasPhoto = (_user?['profilePhoto'] ?? '').toString().isNotEmpty;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          decoration: BoxDecoration(
            color: AppPal.card,
            borderRadius: const BorderRadius.all(Radius.circular(12)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                  color: const Color(0xFFDDDDDD),
                  borderRadius: BorderRadius.circular(2)),
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text('Profile photo',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: _pink),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded, color: _purple),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                title: const Text('Remove photo', style: TextStyle(color: Colors.red)),
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
          ]),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'remove') {
      await _uploadPhoto('');
    } else {
      await _pickPhoto(choice == 'camera' ? ImageSource.camera : ImageSource.gallery);
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final img = await ImagePicker().pickImage(
        source: source,
        imageQuality: 65,
        maxWidth: 480,
        maxHeight: 480,
      );
      if (img == null || !mounted) return;
      final bytes = await img.readAsBytes();
      final lower = img.path.toLowerCase();
      final mime = (img.mimeType != null && img.mimeType!.startsWith('image/'))
          ? img.mimeType!
          : (lower.endsWith('.png') ? 'image/png' : 'image/jpeg');
      await _uploadPhoto('data:$mime;base64,${base64Encode(bytes)}');
    } catch (_) {
      if (mounted) AppUi.snack(context, 'Could not open the photo picker', error: true);
    }
  }

  // photo == '' removes the photo
  Future<void> _uploadPhoto(String photo) async {
    setState(() => _uploadingPhoto = true);
    try {
      final res = await AuthService.updatePhoto(photo);
      if (!mounted) return;
      if (res['success'] == true) {
        setState(() {
          _user = {...?_user, 'profilePhoto': res['profilePhoto']};
        });
        AppUi.snack(context, photo.isEmpty ? 'Photo removed' : 'Photo updated!');
      } else {
        AppUi.snack(context, res['message']?.toString() ?? 'Could not upload photo', error: true);
      }
    } catch (_) {
      if (mounted) AppUi.snack(context, 'Could not upload photo', error: true);
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
        title: const Text('Logout?'),
        content: const Text('You will be signed out of this device.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await AuthService.logout();
    widget.onLogout?.call();
  }

  Future<void> _clearSessions() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
        title: const Text('Clear all sessions?'),
        content: const Text('You will be logged out from all devices.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear all', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final res = await AuthService.clearSessions();
    if (!mounted) return;
    if (res['success'] == true) {
      await AuthService.logout();
      widget.onLogout?.call();
    } else {
      AppUi.snack(context, res['message']?.toString() ?? 'Could not clear sessions', error: true);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.subtract(const Duration(days: 365 * 18)),
      firstDate: DateTime(1950),
      lastDate: now,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: AppPal.picker(_pink),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      _dobCtr.text =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _pink))
          : _error != null && _user == null
              ? _errorView()
              : _content(),
    );
  }

  Widget _errorView() {
    return Column(
      children: [
        _header(),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, color: _pink, size: 48),
                const SizedBox(height: 12),
                Text(_error ?? 'Could not load profile',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppPal.textSub)),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _load,
                  style: ElevatedButton.styleFrom(backgroundColor: _pink, foregroundColor: const Color(0xFF3B1F4F)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _content() {
    final name = (_user?['name'] ?? '').toString();
    return Column(
      children: [
        _header(name: name),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
                16, 0, 16, MediaQuery.of(context).padding.bottom + 40),
            children: [
              const SizedBox(height: 14),
              if (_isFirstTime) _welcomeBanner(),
              _statsCard(),
              const SizedBox(height: 16),
              _formCard(),
              const SizedBox(height: 16),
              _sessionsCard(),
              const SizedBox(height: 16),
              _logoutButton(),
              const SizedBox(height: 14),
              const Center(
                child: Text('Gulabi Charkhi · Kite Battle Arena',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFFB59AB0), fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _header({String name = ''}) {
    final photo = _user?['profilePhoto']?.toString();
    final topPad = MediaQuery.of(context).padding.top;
    const bannerH = 112.0; // gradient height (below the status bar) - taller so the photo circle sits clear of the back button / title row
    const avatar = 96.0;
    // The whole avatar lives INSIDE this SizedBox, so it never spills over the
    // cards below (it used to overlap "My Performance") and taps always work.
    return SizedBox(
      height: topPad + bannerH + avatar / 2 + 6,
      child: Stack(
        children: [
          Container(
            width: double.infinity,
            height: topPad + bannerH,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFFFF58A), Color(0xFFFFBBE1), Color(0xFFDD7BDF)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, topPad + 10, 16, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.maybePop(context),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_back_rounded, color: Color(0xFF3B1F4F), size: 20),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text('My Profile',
                      style: TextStyle(color: Color(0xFF3B1F4F), fontSize: 17, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ),
          Positioned(
            top: topPad + bannerH - avatar / 2,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                onTap: _showPhotoOptions,
                child: SizedBox(
                  width: avatar,
                  height: avatar,
                  child: Stack(
                    children: [
                      Container(
                        width: avatar,
                        height: avatar,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppPal.card, width: 4),
                          color: _pink,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ClipOval(child: _avatarContent(photo, name)),
                      ),
                      Positioned(
                        bottom: 2,
                        right: 2,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: _pink,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarContent(String? photo, String name) {
    if (_uploadingPhoto) {
      return const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2));
    }
    if (photo == null || photo.isEmpty) return _defaultAvatar(name);
    if (photo.startsWith('http')) {
      return Image.network(photo, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _defaultAvatar(name));
    }
    try {
      final Uint8List bytes = base64Decode(photo.contains(',') ? photo.split(',').last : photo);
      return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _defaultAvatar(name));
    } catch (_) {
      return _defaultAvatar(name);
    }
  }

  Widget _defaultAvatar(String name) {
    return Container(
      color: const Color(0xFFDD7BDF),
      child: Icon(Icons.person_rounded, color: Colors.white.withValues(alpha: 0.9), size: 48),
    );
  }

  Widget _welcomeBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppPal.card,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        border: Border.all(color: AppPal.tint),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Welcome to Gulabi Charkhi! 🪁',
                  style: TextStyle(
                    color: _pink,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Tell us your player name and city to get started.',
                  style: TextStyle(fontSize: 12.5, color: AppPal.textSub),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Player stats: team matches + live cut score ───────────────────────────
  int _n(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

  Widget _statsCard() {
    final s = _stats.isNotEmpty
        ? _stats
        : (_user?['stats'] is Map ? Map<String, dynamic>.from(_user!['stats'] as Map) : <String, dynamic>{});
    final cuts = _n(s['cuts']);
    final lost = _n(s['cutsLost']);
    final bouts = _n(s['bouts']);
    final rate = _n(s['boutWinRate']);

    Widget tile(String value, String label, Color color) => Expanded(
          child: Column(children: [
            Text(value,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10.5, color: Color(0xFF9E9E9E), fontWeight: FontWeight.w700)),
          ]),
        );

    return Container(
      decoration: BoxDecoration(color: _cardBg, borderRadius: const BorderRadius.all(Radius.circular(16))),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('My Performance 🪁',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppPal.text)),
        const SizedBox(height: 14),
        Row(children: [
          tile('$cuts', 'KITES CUT', AppPal.green),
          tile('$lost', 'KITES LOST', AppPal.red),
          tile('$bouts', 'BOUTS', _purple),
          tile('$rate%', 'BOUT WIN %', _pink),
        ]),
        Divider(height: 24, color: AppPal.line),
        Row(children: [
          tile('${_n(s['matches'])}', 'TEAM MATCHES', AppPal.text),
          tile('${_n(s['wins'])}', 'TEAM WINS', AppPal.text),
          tile(s['rank'] == null ? '—' : '#${s['rank']}', 'RANK', AppPal.text),
        ]),
        if (_recentBouts.isNotEmpty) ...[
          Divider(height: 24, color: AppPal.line),
          Text('Recent bouts',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: AppPal.text)),
          const SizedBox(height: 8),
          for (final b in _recentBouts.take(8))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: b['result'] == 'W' ? AppPal.greenBg : AppPal.redBg,
                    shape: BoxShape.circle,
                  ),
                  child: Text('${b['result'] ?? ''}',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: b['result'] == 'W' ? AppPal.green : AppPal.red)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                        b['result'] == 'W'
                            ? 'Cut ${(b['against'] ?? '').toString().isEmpty ? "a kite" : "${b['against']}'s kite"}'
                            : 'Kite cut by ${(b['against'] ?? '').toString().isEmpty ? "opponent" : b['against']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppPal.text)),
                    Text('${b['match'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF9E9E9E))),
                  ]),
                ),
              ]),
            ),
        ],
      ]),
    );
  }

  Widget _formCard() {
    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(
            label: 'Player name *',
            controller: _nameCtr,
            hint: 'Your display name',
          ),
          const SizedBox(height: 16),
          _field(
            label: 'Location *',
            controller: _locationCtr,
            hint: 'Your city',
          ),
          const SizedBox(height: 16),
          _field(
            label: 'Date of birth',
            controller: _dobCtr,
            hint: 'YYYY-MM-DD',
            readOnly: true,
            onTap: _pickDate,
          ),
          const SizedBox(height: 16),
          _field(
            label: 'Email address',
            controller: _emailCtr,
            hint: 'your@email.com',
            readOnly: true, // email change is not allowed
            enabled: false,
          ),
          const SizedBox(height: 16),
          _field(
            label: 'Mobile number',
            controller: _phoneCtr,
            hint: '+91 00000 00000',
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 20),
          _saving
              ? const Center(child: CircularProgressIndicator(color: _pink))
              : GestureDetector(
                  onTap: _save,
                  child: Container(
                    height: 50,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [_pink, _purple],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.all(Radius.circular(14)),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'Update',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    String? hint,
    bool readOnly = false,
    bool enabled = true,
    TextInputType? keyboardType,
    VoidCallback? onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: Color(0xFF8B7F8E),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          readOnly: readOnly,
          enabled: enabled,
          keyboardType: keyboardType,
          onTap: onTap,
          style: TextStyle(
            fontSize: 15,
            color: enabled ? AppPal.text : const Color(0xFFB0A0B0),
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Color(0xFFD0C0D0), fontSize: 14),
            isDense: true,
            contentPadding: const EdgeInsets.only(bottom: 8, top: 4),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppPal.line),
            ),
            focusedBorder: const UnderlineInputBorder(
              borderSide: BorderSide(color: _pink, width: 1.5),
            ),
            disabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppPal.line),
            ),
            fillColor: Colors.transparent,
          ),
        ),
      ],
    );
  }

  Widget _sessionsCard() {
    return GestureDetector(
      onTap: () {}, // expandable in future
      child: Container(
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Active sessions',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: AppPal.text,
                    ),
                  ),
                  Text(
                    '${_sessions.length} device${_sessions.length == 1 ? '' : 's'} logged in',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF8B7F8E)),
                  ),
                ],
              ),
            ),
            if (_sessions.length > 1)
              GestureDetector(
                onTap: _clearSessions,
                child: const Text(
                  'Clear all',
                  style: TextStyle(color: _pink, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              )
            else
              const Icon(Icons.chevron_right_rounded, color: Color(0xFFCCB0CC)),
          ],
        ),
      ),
    );
  }

  Widget _logoutButton() {
    return Material(
      color: AppPal.card,
      borderRadius: const BorderRadius.all(Radius.circular(16)),
      child: InkWell(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        onTap: _logout,
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            border: Border.all(color: const Color(0xFFFCA5A5), width: 1.2),
          ),
          alignment: Alignment.center,
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.logout_rounded, color: Color(0xFFDC2626), size: 20),
              SizedBox(width: 10),
              Text(
                'Logout',
                style: TextStyle(
                    color: Color(0xFFDC2626), fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
