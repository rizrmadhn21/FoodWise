
import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import 'add_food_screen.dart';
import 'edit_food_screen.dart';

class FoodCategoryDetailScreen extends StatefulWidget {
  final Map<String, dynamic> kategori;

  const FoodCategoryDetailScreen({
    super.key,
    required this.kategori,
  });

  @override
  State<FoodCategoryDetailScreen> createState() =>
      _FoodCategoryDetailScreenState();
}

class _FoodCategoryDetailScreenState
    extends State<FoodCategoryDetailScreen> {
  List<Map<String, dynamic>> _makanan = [];
  bool _memuat = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ambilMakanan();
  }

  Future<void> _ambilMakanan() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final hasil = await db.rawQuery(
        '''
        SELECT
          f.id,
          f.name,
          f.category_id,
          f.notes,
          COUNT(b.id) AS total_batches,
          MIN(b.expiry_date) AS kedaluwarsa_terdekat
        FROM food_items f
        LEFT JOIN food_batches b
          ON b.food_item_id = f.id
          AND b.is_archived = 0
        WHERE f.category_id = ?
          AND f.is_archived = 0
        GROUP BY f.id
        ORDER BY f.name COLLATE NOCASE ASC
        ''',
        [widget.kategori['id']],
      );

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
    final berhasil = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddFoodScreen(
          kategori: widget.kategori,
        ),
      ),
    );

    if (berhasil == true) {
      await _ambilMakanan();
    }
  }

  Future<void> _editMakanan(Map<String, dynamic> item) async {
    final berhasil = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditFoodScreen(makanan: item),
      ),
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
        icon: const Icon(
          Icons.warning_amber_rounded,
          size: 36,
        ),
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

      final jumlahTerhapus = await db.delete(
        'food_items',
        where: 'id = ? AND is_archived = 0',
        whereArgs: [item['id']],
      );

      if (!mounted) return;

      if (jumlahTerhapus > 0) {
        await _ambilMakanan();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Makanan berhasil dihapus.'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Makanan sudah tidak tersedia.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus makanan: $e'),
        ),
      );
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

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;
    final namaKategori =
        widget.kategori['name']?.toString() ?? 'Kategori Makanan';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          namaKategori,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _bukaFormTambah,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Makanan'),
      ),
      body: _memuat
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 42,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Gagal memuat daftar makanan.',
                        ),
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
                        const SizedBox(height: 80),
                        Icon(
                          Icons.kitchen_rounded,
                          size: 68,
                          color: warna.primary,
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Belum ada makanan',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tambahkan makanan pertama kamu '
                          'ke kategori ini.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 90),
                      ],
                    )
                  : RefreshIndicator(
                      onRefresh: _ambilMakanan,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          16,
                          16,
                          16,
                          100,
                        ),
                        itemCount: _makanan.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = _makanan[index];
                          final jumlahBatch =
                              item['total_batches'] as int? ?? 0;
                          final catatan =
                              item['notes']?.toString() ?? '';
                          final kedaluwarsa =
                              item['kedaluwarsa_terdekat']?.toString();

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
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text('$jumlahBatch batch stok'),
                                    if (kedaluwarsa != null)
                                      Text(
                                        'Kedaluwarsa terdekat: '
                                        '${_formatTanggal(kedaluwarsa)}',
                                      ),
                                    if (catatan.isNotEmpty)
                                      Text(catatan),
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
                                          style: TextStyle(
                                            color: warna.error,
                                          ),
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
