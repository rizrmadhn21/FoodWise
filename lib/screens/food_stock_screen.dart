
import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import 'food_detail_screen.dart';

class FoodStockScreen extends StatefulWidget {
  const FoodStockScreen({super.key});

  @override
  State<FoodStockScreen> createState() => _FoodStockScreenState();
}

class _FoodStockScreenState extends State<FoodStockScreen> {
  List<Map<String, dynamic>> _stok = [];
  List<Map<String, dynamic>> _kategori = [];

  bool _memuat = true;
  String? _error;
  String _pencarian = '';
  String _kategoriTerpilih = 'Semua';

  @override
  void initState() {
    super.initState();
    _muatData();
  }

  Future<void> _muatData() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final kategori = await db.query(
        'food_categories',
        orderBy: 'name COLLATE NOCASE ASC',
      );

      final stok = await db.rawQuery('''
        SELECT
          f.id AS food_id,
          f.name AS food_name,
          f.notes AS food_notes,
          c.name AS category_name,
          b.id AS batch_id,
          b.quantity,
          b.unit,
          b.purchase_date,
          b.expiry_date,
          b.price_per_unit
        FROM food_items f
        LEFT JOIN food_categories c
          ON c.id = f.category_id
        LEFT JOIN food_batches b
          ON b.food_item_id = f.id
          AND b.is_archived = 0
        WHERE f.is_archived = 0
        ORDER BY
          f.name COLLATE NOCASE ASC,
          CASE
            WHEN b.expiry_date IS NULL OR b.expiry_date = ''
            THEN 1 ELSE 0
          END,
          b.expiry_date ASC
      ''');

      if (!mounted) return;

      setState(() {
        _kategori = kategori;
        _stok = stok;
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

  List<Map<String, dynamic>> get _stokTampil {
    return _stok.where((item) {
      final nama = (item['food_name'] ?? '')
          .toString()
          .toLowerCase();

      final kategori = (item['category_name'] ?? '')
          .toString();

      final cocokNama = nama.contains(_pencarian.toLowerCase());
      final cocokKategori = _kategoriTerpilih == 'Semua' ||
          kategori == _kategoriTerpilih;

      return cocokNama && cocokKategori;
    }).toList();
  }

  String _formatJumlah(dynamic jumlah) {
    if (jumlah == null) return '-';

    final nilai = (jumlah as num).toDouble();

    if (nilai == nilai.truncateToDouble()) {
      return nilai.toInt().toString();
    }

    return nilai.toString();
  }

  String _formatTanggal(dynamic tanggal) {
    if (tanggal == null || tanggal.toString().isEmpty) {
      return 'Belum ditentukan';
    }

    final teks = tanggal.toString();
    final bagian = teks.split('-');

    if (bagian.length < 3) return teks;

    return '${bagian[2].substring(0, 2)}/'
        '${bagian[1]}/${bagian[0]}';
  }

  
  String _statusKedaluwarsa(dynamic tanggal) {
    if (tanggal == null || tanggal.toString().trim().isEmpty) {
      return 'Tanggal tidak diketahui';
    }

    final teks = tanggal.toString().trim().split('T').first;
    final kedaluwarsa = DateTime.tryParse(teks);

    if (kedaluwarsa == null) {
      return 'Tanggal tidak valid';
    }

    final sekarang = DateTime.now();
    final hariIni = DateTime(sekarang.year, sekarang.month, sekarang.day);
    final tanggalAkhir = DateTime(
      kedaluwarsa.year,
      kedaluwarsa.month,
      kedaluwarsa.day,
    );

    final selisih = tanggalAkhir.difference(hariIni).inDays;

    if (selisih < 0) return 'Kedaluwarsa';
    if (selisih == 0) return 'Kedaluwarsa hari ini';
    if (selisih <= 3) return 'Segera kedaluwarsa';

    return 'Belum mendekati kedaluwarsa';
  }


  
  Color _warnaStatus(String status, ColorScheme warna) {
    if (status == 'Kedaluwarsa') {
      return warna.error;
    }

    if (status == 'Kedaluwarsa hari ini' ||
        status == 'Segera kedaluwarsa') {
      return Colors.orange.shade800;
    }

    if (status == 'Belum mendekati kedaluwarsa') {
      return warna.primary;
    }

    return warna.onSurfaceVariant;
  }


  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;
    final daftar = _stokTampil;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Stok Makanan',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: () {
              setState(() => _memuat = true);
              _muatData();
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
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
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 44,
                        ),
                        const SizedBox(height: 12),
                        const Text('Gagal memuat stok makanan.'),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () {
                            setState(() => _memuat = true);
                            _muatData();
                          },
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: TextField(
                        onChanged: (nilai) {
                          setState(() => _pencarian = nilai);
                        },
                        decoration: InputDecoration(
                          hintText: 'Cari nama makanan...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _pencarian.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    setState(() => _pencarian = '');
                                  },
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: DropdownButtonFormField<String>(
                        initialValue: _kategoriTerpilih,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Filter kategori',
                          prefixIcon: Icon(Icons.filter_list_rounded),
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: 'Semua',
                            child: Text('Semua Kategori'),
                          ),
                          ..._kategori.map((item) {
                            final nama = item['name'].toString();

                            return DropdownMenuItem(
                              value: nama,
                              child: Text(nama),
                            );
                          }),
                        ],
                        onChanged: (nilai) {
                          if (nilai == null) return;

                          setState(() => _kategoriTerpilih = nilai);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Row(
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            color: warna.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${daftar.length} entri stok',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: daftar.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.inventory_2_outlined,
                                      size: 60,
                                      color: warna.primary,
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Stok tidak ditemukan',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Coba kata kunci atau kategori lain.',
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _muatData,
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  16, 0, 16, 24,
                                ),
                                itemCount: daftar.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final item = daftar[index];
                                  final adaBatch = item['batch_id'] != null;

                                  final nama =
                                      item['food_name']?.toString() ??
                                      'Makanan';

                                  final kategori =
                                      item['category_name']?.toString() ??
                                      'Tanpa kategori';

                                  final status = adaBatch
                                      ? _statusKedaluwarsa(
                                          item['expiry_date'],
                                        )
                                      : 'Belum ada stok';

                                  final jumlah = _formatJumlah(
                                    item['quantity'],
                                  );

                                  final satuan =
                                      item['unit']?.toString() ?? '';

                                  final warnaStatus =
                                      _warnaStatus(status, warna);

                                  
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () async {
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => FoodDetailScreen(
                                              foodId: item['food_id'] as int,
                                              foodName: nama,
                                              categoryName: kategori,
                                            ),
                                          ),
                                        );

                                        if (!mounted) return;
                                        await _muatData();
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Container(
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
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    nama,
                                                    style: const TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    kategori,
                                                    style: TextStyle(
                                                      color: warna.onSurfaceVariant,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 10),
                                                  if (adaBatch) ...[
                                                    Text(
                                                      'Jumlah: $jumlah $satuan',
                                                      style: const TextStyle(
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      'Kedaluwarsa: '
                                                      '${_formatTanggal(item['expiry_date'])}',
                                                      style: const TextStyle(fontSize: 13),
                                                    ),
                                                  ] else
                                                    Text(
                                                      'Belum memiliki batch stok',
                                                      style: TextStyle(
                                                        color: warna.onSurfaceVariant,
                                                        fontSize: 13,
                                                      ),
                                                    ),
                                                  const SizedBox(height: 8),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 9,
                                                      vertical: 5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: warnaStatus.withValues(alpha: 0.12),
                                                      borderRadius: BorderRadius.circular(8),
                                                    ),
                                                    child: Text(
                                                      status,
                                                      style: TextStyle(
                                                        color: warnaStatus,
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Icon(
                                              Icons.chevron_right_rounded,
                                              color: warna.onSurfaceVariant,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                ),
    );
  }
}
