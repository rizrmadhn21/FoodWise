import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../services/expiry_notification_service.dart';
import '../theme/app_theme.dart';
import 'add_food_screen.dart';
import 'edit_food_screen.dart';
import 'food_detail_screen.dart';

import 'package:sqflite/sqflite.dart';

class FoodCategoryDetailScreen extends StatefulWidget {
  final Map<String, dynamic> kategori;

  const FoodCategoryDetailScreen({super.key, required this.kategori});

  @override
  State<FoodCategoryDetailScreen> createState() =>
      _FoodCategoryDetailScreenState();
}

class _RingkasanKategori extends StatelessWidget {
  final String judul;
  final String nilai;

  const _RingkasanKategori({required this.judul, required this.nilai});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          nilai,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(judul, textAlign: TextAlign.center),
      ],
    );
  }
}

class _FoodCategoryDetailScreenState extends State<FoodCategoryDetailScreen> {
  List<Map<String, dynamic>> _makanan = [];
  bool _memuat = true;
  String? _error;
  String _pencarianMakanan = '';

  List<Map<String, dynamic>> get _makananTersaring {
    final query = _pencarianMakanan.trim().toLowerCase();
    if (query.isEmpty) return _makanan;
    return _makanan
        .where((item) => item['name'].toString().toLowerCase().contains(query))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _ambilMakanan();
  }

  Future<void> _ambilMakanan() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final hasil = await db.rawQuery('''
        SELECT
          f.id,
          f.name,
          f.category_id,
          c.name AS source_category_name,
          f.notes,
          COUNT(b.id) AS total_batches,
          COALESCE(SUM(b.quantity), 0) AS total_quantity,
          COUNT(DISTINCT b.unit) AS unit_types,
          MIN(b.unit) AS unit,
          MIN(b.expiry_date) AS kedaluwarsa_terdekat
        FROM food_items f
        LEFT JOIN food_categories c ON c.id = f.category_id
        LEFT JOIN food_batches b
          ON b.food_item_id = f.id
          AND b.is_archived = 0
        WHERE f.category_id IN (${(widget.kategori['category_ids'] as List).map((_) => '?').join(', ')})
          AND f.is_archived = 0
        GROUP BY f.id
        ORDER BY f.name COLLATE NOCASE ASC
        ''', widget.kategori['category_ids'] as List<int>);

      if (!mounted) return;

      setState(() {
        _makanan = hasil;
        _error = null;
        _memuat = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _memuat = false;
      });
    }
  }

  Future<void> _bukaFormTambah() async {
    final sumber =
        widget.kategori['source_categories'] as List<dynamic>? ??
        [widget.kategori];
    Map<String, dynamic>? kategoriDipilih;

    if (sumber.length == 1) {
      kategoriDipilih = Map<String, dynamic>.from(sumber.single as Map);
    } else {
      kategoriDipilih = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Pilih kategori makanan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: sumber.map((kategori) {
              final item = Map<String, dynamic>.from(kategori as Map);
              return ListTile(
                title: Text(item['name'].toString()),
                onTap: () => Navigator.pop(dialogContext, item),
              );
            }).toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
          ],
        ),
      );
    }

    if (kategoriDipilih == null || !mounted) return;
    final berhasil = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddFoodScreen(kategori: kategoriDipilih!),
      ),
    );

    if (berhasil == true) {
      await _ambilMakanan();
    }
  }

  Future<void> _editMakanan(Map<String, dynamic> item) async {
    final berhasil = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => EditFoodScreen(makanan: item)),
    );

    if (berhasil == true) {
      await _ambilMakanan();
    }
  }

  Future<void> _hapusMakanan(Map<String, dynamic> item) async {
    final nama = item['name']?.toString() ?? 'Makanan';
    final jumlahBatch = item['total_batches'] as int? ?? 0;

    final setuju = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, size: 36),
        title: const Text('Hapus Makanan?'),
        content: Text(
          'Makanan "$nama" akan dihapus permanen.'
          '${jumlahBatch > 0 ? '\n\nSebanyak $jumlahBatch batch stok '
                    'terkait juga akan terhapus.' : ''}'
          '\n\nTindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );

    if (setuju != true) return;

    try {
      final db = await DatabaseHelper.instance.database;

      final jumlahTerhapus = await db.transaction((txn) async {
        final foodId = item['id'] as int;

        // Ambil identitas sinkronisasi makanan sebelum dihapus.
        final dataMakanan = await txn.query(
          'food_items',
          columns: ['sync_id', 'synced_at'],
          where: 'id = ? AND is_archived = 0',
          whereArgs: [foodId],
          limit: 1,
        );

        if (dataMakanan.isEmpty) return 0;

        final syncId = dataMakanan.first['sync_id']?.toString();
        final syncedAt = dataMakanan.first['synced_at'];

        if (syncId == null || syncId.isEmpty) {
          throw StateError('Sync ID makanan tidak ditemukan.');
        }

        // Ambil identitas seluruh batch sebelum cascade delete.
        final daftarBatch = await txn.query(
          'food_batches',
          columns: ['sync_id'],
          where: 'food_item_id = ?',
          whereArgs: [foodId],
        );

        // Hapus makanan. Batch ikut terhapus melalui cascade.
        final jumlah = await txn.delete(
          'food_items',
          where: 'id = ? AND is_archived = 0',
          whereArgs: [foodId],
        );

        if (jumlah == 0) return 0;

        // Hapus antrean batch yang sudah tidak relevan.
        for (final batch in daftarBatch) {
          final batchSyncId = batch['sync_id']?.toString();

          if (batchSyncId != null && batchSyncId.isNotEmpty) {
            await txn.delete(
              'sync_queue',
              where: 'entity_type = ? AND sync_id = ?',
              whereArgs: ['food_batches', batchSyncId],
            );
          }
        }

        if (syncedAt != null) {
          // Makanan pernah tersinkron: kirim instruksi delete ke Supabase.
          await txn.insert('sync_queue', {
            'entity_type': 'food_items',
            'sync_id': syncId,
            'operation': 'delete',
            'created_at': DateTime.now().toIso8601String(),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        } else {
          // Belum pernah tersinkron: cukup batalkan antrean lokal.
          await txn.delete(
            'sync_queue',
            where: 'entity_type = ? AND sync_id = ?',
            whereArgs: ['food_items', syncId],
          );
        }

        return jumlah;
      });
      if (jumlahTerhapus > 0) {
        await ExpiryNotificationService.instance.reconcileSchedules();
      }

      if (!mounted) return;

      if (jumlahTerhapus > 0) {
        await _ambilMakanan();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Makanan berhasil dihapus.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Makanan sudah tidak tersedia.')),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menghapus makanan: $e')));
    }
  }

  String _formatTanggal(String? tanggal) {
    if (tanggal == null || tanggal.isEmpty) {
      return 'Belum ditentukan';
    }

    final bagian = tanggal.split('-');

    if (bagian.length != 3) return tanggal;

    return '${bagian[2]}/${bagian[1]}/${bagian[0]}';
  }

  Future<void> _bukaDetailMakanan(Map<String, dynamic> item) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodDetailScreen(
          foodId: item['id'] as int,
          foodName: item['name']?.toString() ?? 'Makanan',
          categoryName:
              item['source_category_name']?.toString() ??
              widget.kategori['name'].toString(),
        ),
      ),
    );
    if (mounted) await _ambilMakanan();
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;
    final namaKategori =
        widget.kategori['name']?.toString() ?? 'Kategori Makanan';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          namaKategori,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _bukaFormTambah,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Makanan'),
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 42),
                    const SizedBox(height: 12),
                    const Text('Gagal memuat daftar makanan.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _memuat = true;
                          _error = null;
                        });
                        _ambilMakanan();
                      },
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            )
          : _makanan.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'Makanan dalam kategori ini',
                  style: TextStyle(color: warna.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (value) =>
                      setState(() => _pencarianMakanan = value),
                  decoration: InputDecoration(
                    hintText: 'Cari makanan',
                    prefixIcon: const Icon(Icons.search_rounded),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppTheme.controlRadius,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 56),
                Icon(Icons.kitchen_rounded, size: 68, color: warna.primary),
                const SizedBox(height: 18),
                const Text(
                  'Belum ada makanan',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Tambahkan makanan pertama kamu '
                  'ke kategori ini.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 36),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Ringkasan kategori',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        const Expanded(
                          child: _RingkasanKategori(
                            judul: 'Jumlah makanan',
                            nilai: '0',
                          ),
                        ),
                        Expanded(
                          child: _RingkasanKategori(
                            judul: 'Total batch aktif',
                            nilai: '0',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : RefreshIndicator(
              onRefresh: _ambilMakanan,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                itemCount: _makananTersaring.length + 2,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Makanan dalam kategori ini',
                            style: TextStyle(color: warna.onSurfaceVariant),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            onChanged: (value) =>
                                setState(() => _pencarianMakanan = value),
                            decoration: InputDecoration(
                              hintText: 'Cari makanan',
                              prefixIcon: const Icon(Icons.search_rounded),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppTheme.controlRadius,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  if (index == _makananTersaring.length + 1) {
                    final totalBatch = _makanan.fold<int>(
                      0,
                      (total, item) =>
                          total +
                          ((item['total_batches'] as num?)?.toInt() ?? 0),
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.fromLTRB(4, 14, 4, 8),
                          child: Text(
                            'Ringkasan kategori',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _RingkasanKategori(
                                    judul: 'Jumlah makanan',
                                    nilai: '${_makanan.length}',
                                  ),
                                ),
                                Expanded(
                                  child: _RingkasanKategori(
                                    judul: 'Total batch aktif',
                                    nilai: '$totalBatch',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  final item = _makananTersaring[index - 1];
                  final jumlahBatch = item['total_batches'] as int? ?? 0;
                  final catatan = item['notes']?.toString() ?? '';
                  final kedaluwarsa = item['kedaluwarsa_terdekat']?.toString();
                  final jumlah = (item['total_quantity'] as num).toDouble();
                  final tipeSatuan = (item['unit_types'] as num).toInt();
                  final jumlahTersedia = jumlah == jumlah.truncateToDouble()
                      ? jumlah.toInt().toString()
                      : jumlah.toString();
                  final keteranganStok = jumlahBatch == 0
                      ? 'Tidak ada batch aktif'
                      : jumlah <= 0
                      ? 'Stok habis'
                      : tipeSatuan == 1
                      ? '$jumlahTersedia ${item['unit']} tersedia'
                      : '$jumlahBatch batch aktif · satuan beragam';

                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(12),
                      leading: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: warna.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.restaurant_rounded,
                          color: warna.primary,
                        ),
                      ),
                      title: Text(
                        item['name']?.toString() ?? 'Makanan',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onTap: () => _bukaDetailMakanan(item),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(keteranganStok),
                            if (kedaluwarsa != null)
                              Text(
                                'Kedaluwarsa terdekat: '
                                '${_formatTanggal(kedaluwarsa)}',
                              ),
                            if (catatan.isNotEmpty) Text(catatan),
                          ],
                        ),
                      ),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Kelola makanan',
                        onSelected: (aksi) {
                          if (aksi == 'edit') {
                            _editMakanan(item);
                          } else if (aksi == 'hapus') {
                            _hapusMakanan(item);
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem<String>(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined),
                                SizedBox(width: 10),
                                Text('Edit makanan'),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'hapus',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.delete_outline_rounded,
                                  color: warna.error,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Hapus makanan',
                                  style: TextStyle(color: warna.error),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
