import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../theme/app_theme.dart';
import 'category_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _jumlahKategori = 0;
  int _jumlahMakanan = 0;
  int _jumlahStok = 0;
  int _perluPerhatian = 0;

  bool _memuat = true;
  bool _gagalMemuat = false;

  @override
  void initState() {
    super.initState();
    _ambilRingkasan();
  }

  Future<void> _ambilRingkasan() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final hasil = await db.rawQuery('''
        SELECT
          (SELECT COUNT(*)
           FROM food_categories) AS jumlah_kategori,

          (SELECT COUNT(*)
           FROM food_items
           WHERE is_archived = 0) AS jumlah_makanan,

          (SELECT COUNT(DISTINCT f.id)
           FROM food_items f
           INNER JOIN food_batches b
             ON b.food_item_id = f.id
           WHERE f.is_archived = 0
             AND b.is_archived = 0
             AND b.quantity > 0) AS jumlah_stok,

          (SELECT COUNT(DISTINCT f.id)
           FROM food_items f
           INNER JOIN food_batches b
             ON b.food_item_id = f.id
           WHERE f.is_archived = 0
             AND b.is_archived = 0
             AND b.quantity > 0
             AND b.expiry_date IS NOT NULL
             AND TRIM(b.expiry_date) != ''
             AND date(b.expiry_date)
                 <= date('now', 'localtime', '+3 days')
          ) AS perlu_perhatian
      ''');

      if (!mounted) return;

      final data = hasil.first;

      setState(() {
        _jumlahKategori =
            (data['jumlah_kategori'] as num).toInt();
        _jumlahMakanan =
            (data['jumlah_makanan'] as num).toInt();
        _jumlahStok =
            (data['jumlah_stok'] as num).toInt();
        _perluPerhatian =
            (data['perlu_perhatian'] as num).toInt();

        _memuat = false;
        _gagalMemuat = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _memuat = false;
        _gagalMemuat = true;
      });
    }
  }

  Future<void> _bukaKategori() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CategoryScreen(),
      ),
    );

    if (mounted) {
      await _ambilRingkasan();
    }
  }

  String _nilai(int angka) {
    if (_memuat) return '...';
    if (_gagalMemuat) return '—';
    return angka.toString();
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(
              Icons.eco_rounded,
              color: AppTheme.primary,
              size: 30,
            ),
            const SizedBox(width: 8),
            const Text(
              'FoodWise',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _ambilRingkasan,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF2E7D32),
                    Color(0xFF66BB6A),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.restaurant_menu_rounded,
                    size: 38,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Kenali Makananmu!',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Cari tahu informasi makanan, '
                    'kenali kandungannya, dan kurangi '
                    'risiko membuang makanan sia-sia.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _bukaKategori,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppTheme.primary,
                    ),
                    child: const Text('Jelajahi Kategori'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            Text(
              'Ringkasan Stok',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Pantau persediaan dan tanggal kedaluwarsa makananmu.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: warna.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 14),

            
              SizedBox(
                height: 180,
                child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  SizedBox(
                    width: 175,
                    child: _StatistikCard(
                      icon: Icons.inventory_2_rounded,
                      judul: 'Makanan Terdaftar',
                      nilai: _nilai(_jumlahMakanan),
                      warna: warna.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 175,
                    child: _StatistikCard(
                      icon: Icons.check_circle_outline_rounded,
                      judul: 'Makanan dengan Stok',
                      nilai: _nilai(_jumlahStok),
                      warna: const Color(0xFF388E3C),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 175,
                    child: _StatistikCard(
                      icon: Icons.warning_amber_rounded,
                      judul: 'Perlu Perhatian',
                      nilai: _nilai(_perluPerhatian),
                      warna: const Color(0xFFE58A20),
                      keterangan: 'Kedaluwarsa atau dalam 3 hari',
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),


            if (_gagalMemuat) ...[
              const SizedBox(height: 10),
              Text(
                'Ringkasan gagal dimuat. Tarik layar ke bawah '
                'untuk mencoba lagi.',
                style: TextStyle(color: warna.error),
              ),
            ],

            const SizedBox(height: 28),

            Text(
              'Jelajahi FoodWise',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 14),

            _MenuCard(
              icon: Icons.category_rounded,
              judul: 'Kategori Makanan',
              deskripsi: _memuat
                  ? 'Memuat kategori...'
                  : _gagalMemuat
                      ? 'Kategori tersedia'
                      : '$_jumlahKategori kategori tersedia',
              warna: warna.primary,
              onTap: _bukaKategori,
            ),
            const SizedBox(height: 12),

            const _MenuCard(
              icon: Icons.document_scanner_rounded,
              judul: 'Identifikasi Makanan',
              deskripsi: 'Kenali makanan melalui gambar',
              warna: Color(0xFFEF8F36),
              belumAktif: true,
            ),
            const SizedBox(height: 12),

            const _MenuCard(
              icon: Icons.chat_bubble_rounded,
              judul: 'Asisten Makanan AI',
              deskripsi:
                  'Tanyakan rasa, aroma, dan informasi makanan',
              warna: Color(0xFF6385D9),
              belumAktif: true,
            ),
            const SizedBox(height: 24),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: warna.primaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline_rounded, size: 28),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tahukah Kamu?',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Memahami kondisi dan cara penyimpanan '
                          'makanan dapat membantu mengurangi '
                          'pemborosan makanan.',
                          style: TextStyle(height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


  class _StatistikCard extends StatelessWidget {
    final IconData icon;
    final String judul;
    final String nilai;
    final Color warna;
    final String? keterangan;

    const _StatistikCard({
      required this.icon,
      required this.judul,
      required this.nilai,
      required this.warna,
      this.keterangan,
    });

    @override
    Widget build(BuildContext context) {
      final tema = Theme.of(context);

      return Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: warna.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: warna,
                  size: 22,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                nilai,
                style: tema.textTheme.headlineMedium?.copyWith(
                  color: warna,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                judul,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (keterangan != null) ...[
                const SizedBox(height: 3),
                Text(
                  keterangan!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
  }


class _MenuCard extends StatelessWidget {
  final IconData icon;
  final String judul;
  final String deskripsi;
  final Color warna;
  final VoidCallback? onTap;
  final bool belumAktif;

  const _MenuCard({
    required this.icon,
    required this.judul,
    required this.deskripsi,
    required this.warna,
    this.onTap,
    this.belumAktif = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: warna.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: warna),
        ),
        title: Text(
          judul,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(deskripsi),
        ),
        trailing: belumAktif
            ? const Icon(Icons.lock_outline_rounded, size: 20)
            : const Icon(Icons.arrow_forward_ios_rounded, size: 16),
        onTap: onTap,
      ),
    );
  }
}
