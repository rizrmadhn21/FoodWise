import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../services/auth_service.dart';
import 'expiry_reminder_screen.dart';
import '../theme/app_theme.dart';
import 'category_screen.dart';
import 'food_waste_history_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'archived_batches_screen.dart';
import 'food_ai_chat_screen.dart';

class HomeScreen extends StatefulWidget {
  final void Function({bool perluPerhatian}) onOpenStock;
  final AuthService authService;
  final Future<void> Function() onLogout;

  const HomeScreen({
    super.key,
    required this.onOpenStock,
    required this.authService,
    required this.onLogout,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _jumlahMakanan = 0;
  int _jumlahStok = 0;
  int _perluPerhatian = 0;
  List<Map<String, dynamic>> _makananPerhatian = [];
  LocalUserProfile? _homeProfile;
  bool _memuat = true;
  bool _gagalMemuat = false;

  @override
  void initState() {
    super.initState();
    _ambilRingkasan();
    _muatProfil();
  }

  Future<void> _muatProfil() async {
    try {
      final profile = await widget.authService.loadProfile();
      if (!mounted) return;
      setState(() => _homeProfile = profile);
    } catch (_) {
      // Keep the default profile icon when account metadata is unavailable.
    }
  }

  Future<void> _ambilRingkasan() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final hasil = await db.rawQuery('''
        SELECT
          (SELECT COUNT(*) FROM food_items WHERE is_archived = 0)
            AS jumlah_makanan,
          (SELECT COUNT(DISTINCT f.id)
           FROM food_items f
           INNER JOIN food_batches b ON b.food_item_id = f.id
           WHERE f.is_archived = 0 AND b.is_archived = 0 AND b.quantity > 0)
            AS jumlah_stok,
          (SELECT COUNT(DISTINCT f.id)
           FROM food_items f
           INNER JOIN food_batches b ON b.food_item_id = f.id
           WHERE f.is_archived = 0 AND b.is_archived = 0 AND b.quantity > 0
             AND b.expiry_date IS NOT NULL AND TRIM(b.expiry_date) != ''
             AND date(b.expiry_date) BETWEEN date('now', 'localtime')
                 AND date('now', 'localtime', '+7 days'))
            AS perlu_perhatian
      ''');
      final perhatian = await db.rawQuery('''
        SELECT f.id AS food_id, f.name AS food_name, c.name AS category_name,
               MIN(date(b.expiry_date)) AS expiry_date
        FROM food_items f
        INNER JOIN food_batches b ON b.food_item_id = f.id
        LEFT JOIN food_categories c ON c.id = f.category_id
        WHERE f.is_archived = 0 AND b.is_archived = 0 AND b.quantity > 0
          AND b.expiry_date IS NOT NULL AND TRIM(b.expiry_date) != ''
          AND date(b.expiry_date) BETWEEN date('now', 'localtime')
              AND date('now', 'localtime', '+7 days')
        GROUP BY f.id
        ORDER BY MIN(date(b.expiry_date)) ASC, f.name COLLATE NOCASE ASC
        LIMIT 3
      ''');

      if (!mounted) return;
      final data = hasil.first;
      setState(() {
        _jumlahMakanan = (data['jumlah_makanan'] as num).toInt();
        _jumlahStok = (data['jumlah_stok'] as num).toInt();
        _perluPerhatian = (data['perlu_perhatian'] as num).toInt();
        _makananPerhatian = perhatian;
        _memuat = false;
        _gagalMemuat = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _memuat = false;
        _gagalMemuat = true;
      });
    }
  }

  String _nilai(int angka) => _memuat
      ? '...'
      : _gagalMemuat
      ? '—'
      : '$angka';

  String _statusPerhatian(dynamic value) {
    final date = DateTime.tryParse(value?.toString().split('T').first ?? '');
    if (date == null) return 'Tanggal tidak diketahui';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = DateTime(
      date.year,
      date.month,
      date.day,
    ).difference(today).inDays;
    if (days < 0) return 'Kedaluwarsa';
    if (days == 0) return 'Kedaluwarsa hari ini';
    return 'Kedaluwarsa dalam $days hari';
  }

  Future<void> _bukaKategori() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CategoryScreen()),
    );
    if (mounted) await _ambilRingkasan();
  }

  Future<void> _bukaMenu(String pilihan) async {
    if (pilihan == 'reminders') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ExpiryReminderScreen()),
      );
      return;
    }
    if (pilihan == 'archive') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ArchivedBatchesScreen()),
      );
      return;
    }
    if (pilihan == 'history') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const FoodWasteHistoryScreen()),
      );
      return;
    }
    if (pilihan == 'settings') {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SettingsScreen(
            authService: widget.authService,
            onLogout: widget.onLogout,
          ),
        ),
      );
    }
  }

  Future<void> _bukaMenuDrawer(String pilihan) async {
    Navigator.pop(context);
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    await _bukaMenu(pilihan);
  }

  Future<void> _bukaProfil() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          authService: widget.authService,
          onLogout: widget.onLogout,
        ),
      ),
    );
    if (mounted) await _muatProfil();
  }

  Widget _ikonProfil() {
    final avatarUrl = _homeProfile?.avatarUrl;
    if (avatarUrl == null || avatarUrl.isEmpty) {
      return const Icon(Icons.account_circle_outlined);
    }

    return ClipOval(
      child: Image.network(
        avatarUrl,
        width: 32,
        height: 32,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            const Icon(Icons.account_circle_outlined),
      ),
    );
  }

  Widget _itemDrawer(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool selected = false,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.white),
      title: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 15),
      ),
      selected: selected,
      selectedTileColor: Colors.white.withValues(alpha: 0.16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onTap: onTap,
    );
  }

  Widget _logoFoodWise(double size) {
    return Transform.translate(
      offset: Offset(0, -size * 0.155),
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          'assets/images/foodwise_bag_logo.png',
          fit: BoxFit.cover,
          semanticLabel: 'Logo FoodWise',
        ),
      ),
    );
  }

  Widget _drawer() {
    return Drawer(
      width: 292,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: AppTheme.greenGradient,
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 16),
                child: Row(
                  children: [
                    _logoFoodWise(52),
                    const SizedBox(width: 10),
                    const Text(
                      'foodwise',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Text(
                  'LAINNYA',
                  style: TextStyle(
                    color: Color(0xFFD7EBD8),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              _itemDrawer(
                Icons.notifications_active_outlined,
                'Pengingat Kedaluwarsa',
                () => _bukaMenuDrawer('reminders'),
              ),
              _itemDrawer(
                Icons.archive_outlined,
                'Arsip Batch',
                () => _bukaMenuDrawer('archive'),
              ),
              _itemDrawer(
                Icons.recycling_rounded,
                'Riwayat Sampah',
                () => _bukaMenuDrawer('history'),
              ),
              _itemDrawer(
                Icons.settings_outlined,
                'Pengaturan',
                () => _bukaMenuDrawer('settings'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      drawer: _drawer(),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 48,
        titleSpacing: 24,
        actionsPadding: const EdgeInsets.only(right: 20),
        title: Builder(
          builder: (context) => InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Scaffold.of(context).openDrawer(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _logoFoodWise(40),
                const SizedBox(width: 8),
                ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: AppTheme.greenGradient,
                  ).createShader(bounds),
                  blendMode: BlendMode.srcIn,
                  child: const Text(
                    'foodwise',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Profil',
            onPressed: _bukaProfil,
            icon: _ikonProfil(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _ambilRingkasan,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 250,
              child: Image.asset(
                'assets/images/home_banner.jpeg',
                fit: BoxFit.cover,
                semanticLabel: 'Persediaan makanan FoodWise',
              ),
            ),
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Padding(padding: const EdgeInsets.symmetric(horizontal: 2)),
                const SizedBox(height: 80),
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppTheme.greenGradient,
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Ringkasan Stok',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => widget.onOpenStock(),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Row(
                              children: [
                                Text('Lihat Semua'),
                                Icon(Icons.chevron_right_rounded),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _kartuRingkasan(
                            _ikonKubus(),
                            _nilai(_jumlahMakanan),
                            'Makanan\nTerdaftar',
                            Colors.white,
                          ),
                          const SizedBox(width: 10),
                          _kartuRingkasan(
                            _ikonRingkasan(
                              Icons.check_circle_rounded,
                              const Color(0xFFE8F5E9),
                              AppTheme.primary,
                            ),
                            _nilai(_jumlahStok),
                            'Dengan\nStok',
                            const Color(0xFFE8F5E9),
                          ),
                          const SizedBox(width: 10),
                          _kartuRingkasan(
                            _ikonPeringatanRingkasan(),
                            _nilai(_perluPerhatian),
                            'Perlu\nPerhatian',
                            const Color(0xFFE8F5E9),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    'Akses cepat',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _aksiCepat(
                      Icons.add_rounded,
                      'Tambah makanan',
                      () => _bukaKategori(),
                    ),
                    _aksiCepat(
                      Icons.check_rounded,
                      'Gunakan',
                      () => widget.onOpenStock(),
                    ),
                    _aksiCepat(
                      Icons.recycling_rounded,
                      'Catat sampah',
                      () => widget.onOpenStock(),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Perlu perhatian',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      TextButton(
                        onPressed: () async => _bukaMenu('reminders'),
                        child: const Text('Lihat semua'),
                      ),
                    ],
                  ),
                ),
                if (_gagalMemuat)
                  const Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Ringkasan gagal dimuat. Tarik layar untuk mencoba lagi.',
                      ),
                    ),
                  )
                else if (_makananPerhatian.isEmpty)
                  const Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('Belum ada makanan yang perlu diperhatikan.'),
                    ),
                  )
                else
                  ..._makananPerhatian.map((item) {
                    final status = _statusPerhatian(item['expiry_date']);
                    final date = DateTime.tryParse(
                      item['expiry_date']?.toString() ?? '',
                    );
                    final now = DateTime.now();
                    final today = DateTime(now.year, now.month, now.day);
                    final days = date == null
                        ? 0
                        : DateTime(
                            date.year,
                            date.month,
                            date.day,
                          ).difference(today).inDays;
                    final urgent = days <= 3;
                    final alertColor = urgent
                        ? const Color(0xFFC62828)
                        : const Color(0xFFF9A825);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          AppTheme.cardRadius,
                        ),
                        side: BorderSide(color: colors.outlineVariant),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        leading: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: alertColor.withValues(alpha: 0.12),
                          ),
                          child: Icon(
                            urgent
                                ? Icons.warning_rounded
                                : Icons.notifications_active_rounded,
                            color: alertColor,
                          ),
                        ),
                        title: Text(
                          item['food_name']?.toString() ?? 'Makanan',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(status),
                        trailing: Builder(
                          builder: (context) {
                            final label = days < 0
                                ? 'Lewat'
                                : days == 0
                                ? 'Hari ini'
                                : '$days hari lagi';
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: alertColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(24),
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: alertColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          },
                        ),
                        onTap: () => widget.onOpenStock(perluPerhatian: true),
                      ),
                    );
                  }),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    'Asisten AI',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                    side: BorderSide(color: colors.outlineVariant),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(14),
                    leading: CircleAvatar(
                      radius: 24,
                      backgroundColor: colors.secondaryContainer,
                      child: ShaderMask(
                        shaderCallback: (bounds) => LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            const Color(0xFF64B5F6),
                            const Color(0xFF1565C0),
                          ],
                        ).createShader(bounds),
                        child: const CustomPaint(
                          size: Size(30, 30),
                          painter: _GeminiSparklePainter(),
                        ),
                      ),
                    ),
                    title: const Text(
                      'Tanya seputar makanan',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text(
                      'Cek suhu penyimpanan dan gunakan makanan yang lebih dulu kedaluwarsa.',
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const FoodAIChatScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _ikonRingkasan(IconData icon, Color background, Color foreground) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, color: foreground, size: 28),
    );
  }

  Widget _ikonKubus() {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppTheme.primaryLight,
        shape: BoxShape.circle,
      ),
      child: const Center(
        child: CustomPaint(size: Size(28, 28), painter: _FoodCubePainter()),
      ),
    );
  }

  Widget _ikonPeringatanRingkasan() {
    return SizedBox(
      width: 48,
      height: 48,
      child: ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFD84D), Color(0xFFE5A900)],
        ).createShader(bounds),
        blendMode: BlendMode.srcIn,
        child: const Icon(Icons.warning_rounded, color: Colors.white, size: 36),
      ),
    );
  }

  Widget _kartuRingkasan(Widget icon, String nilai, String label, Color bg) {
    return Expanded(
      child: Container(
        constraints: const BoxConstraints(minHeight: 132),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(height: 4),
            Text(
              nilai,
              style: const TextStyle(
                color: Color(0xFF26382B),
                fontWeight: FontWeight.bold,
                fontSize: 23,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF26382B),
                fontWeight: FontWeight.w600,
                fontSize: 14,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _aksiCepat(IconData icon, String label, VoidCallback onTap) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 108,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: icon == Icons.add_rounded
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: AppTheme.greenGradient,
                        )
                      : null,
                  color: icon == Icons.add_rounded
                      ? null
                      : colors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: icon == Icons.add_rounded
                      ? Colors.white
                      : colors.onPrimaryContainer,
                  size: 28,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GeminiSparklePainter extends CustomPainter {
  const _GeminiSparklePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final path = Path()
      ..moveTo(width * 0.5, 0)
      ..cubicTo(
        width * 0.43,
        height * 0.36,
        width * 0.36,
        height * 0.43,
        0,
        height * 0.5,
      )
      ..cubicTo(
        width * 0.36,
        height * 0.57,
        width * 0.43,
        height * 0.64,
        width * 0.5,
        height,
      )
      ..cubicTo(
        width * 0.57,
        height * 0.64,
        width * 0.64,
        height * 0.57,
        width,
        height * 0.5,
      )
      ..cubicTo(
        width * 0.64,
        height * 0.43,
        width * 0.57,
        height * 0.36,
        width * 0.5,
        0,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _GeminiSparklePainter oldDelegate) => false;
}

class _FoodCubePainter extends CustomPainter {
  const _FoodCubePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final top = Path()
      ..moveTo(size.width * 0.5, size.height * 0.04)
      ..lineTo(size.width * 0.94, size.height * 0.27)
      ..lineTo(size.width * 0.5, size.height * 0.5)
      ..lineTo(size.width * 0.06, size.height * 0.27)
      ..close();
    final left = Path()
      ..moveTo(size.width * 0.06, size.height * 0.27)
      ..lineTo(size.width * 0.5, size.height * 0.5)
      ..lineTo(size.width * 0.5, size.height * 0.96)
      ..lineTo(size.width * 0.06, size.height * 0.73)
      ..close();
    final right = Path()
      ..moveTo(size.width * 0.94, size.height * 0.27)
      ..lineTo(size.width * 0.5, size.height * 0.5)
      ..lineTo(size.width * 0.5, size.height * 0.96)
      ..lineTo(size.width * 0.94, size.height * 0.73)
      ..close();

    final bounds = Offset.zero & size;
    canvas
      ..drawPath(
        top,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE2BA87), Color(0xFFC8955A)],
          ).createShader(bounds),
      )
      ..drawPath(
        left,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFC8955A), Color(0xFFA66C32)],
          ).createShader(bounds),
      )
      ..drawPath(
        right,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFB47A3C), Color(0xFF8F5726)],
          ).createShader(bounds),
      );
    final edge = Paint()
      ..color = const Color(0xFF8F5726)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    canvas
      ..drawPath(top, edge)
      ..drawPath(left, edge)
      ..drawPath(right, edge);
  }

  @override
  bool shouldRepaint(covariant _FoodCubePainter oldDelegate) => false;
}
