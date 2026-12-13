import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../theme/app_theme.dart';
import 'food_detail_screen.dart';

class FoodStockScreen extends StatefulWidget {
  final bool filterPerluPerhatian;

  const FoodStockScreen({super.key, this.filterPerluPerhatian = false});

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
  String _filterStatus = 'Semua';

  @override
  void didUpdateWidget(covariant FoodStockScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filterPerluPerhatian != widget.filterPerluPerhatian) {
      _kategoriTerpilih = 'Semua';
      _pencarian = '';
      _filterStatus = 'Semua';
    }
  }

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

      final barisStok = await db.rawQuery('''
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
      final perMakanan = <int, Map<String, dynamic>>{};
      for (final baris in barisStok) {
        final id = baris['food_id'] as int;
        final item = perMakanan.putIfAbsent(id, () {
          return {
            ...baris,
            'batches': <Map<String, dynamic>>[],
            'quantity_by_unit': <String, double>{},
          };
        });

        if (baris['batch_id'] == null) continue;
        final batch = Map<String, dynamic>.from(baris);
        (item['batches'] as List<Map<String, dynamic>>).add(batch);
        final unit = baris['unit']?.toString() ?? 'pcs';
        final quantity = (baris['quantity'] as num).toDouble();
        final quantityByUnit = item['quantity_by_unit'] as Map<String, double>;
        quantityByUnit.update(
          unit,
          (total) => total + quantity,
          ifAbsent: () => quantity,
        );
      }
      final stok = perMakanan.values.map((item) {
        final batches = item['batches'] as List<Map<String, dynamic>>;
        final totals = item['quantity_by_unit'] as Map<String, double>;
        final summary = totals.entries
            .map((entry) => '${_formatJumlah(entry.value)} ${entry.key}')
            .join(' · ');
        return {
          ...item,
          'total_quantity': totals.values.fold<double>(0, (a, b) => a + b),
          'quantity_summary': summary,
          'batch_count': batches.length,
          'attention': batches.any((batch) {
            final status = _statusKedaluwarsa(batch['expiry_date']);
            return status == 'Kedaluwarsa' ||
                status == 'Kedaluwarsa hari ini' ||
                status == 'Segera kedaluwarsa';
          }),
        };
      }).toList();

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
      final nama = (item['food_name'] ?? '').toString().toLowerCase();

      final kategori = _labelKategori(
        (item['category_name'] ?? 'Tanpa kategori').toString(),
      );

      final cocokNama = nama.contains(_pencarian.toLowerCase());
      final cocokKategori =
          _kategoriTerpilih == 'Semua' || kategori == _kategoriTerpilih;
      final totalStok = (item['total_quantity'] as num).toDouble();
      final tersedia = totalStok > 0;
      final cocokStatus =
          _filterStatus == 'Semua' ||
          (_filterStatus == 'Tersedia' && tersedia) ||
          (_filterStatus == 'Habis' && !tersedia);
      final cocokPerhatian =
          !widget.filterPerluPerhatian || item['attention'] == true;

      return cocokNama && cocokKategori && cocokStatus && cocokPerhatian;
    }).toList();
  }

  List<String> get _kategoriFilter =>
      _kategori
          .map((item) => _labelKategori(item['name'].toString()))
          .toSet()
          .toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  String _formatJumlah(dynamic jumlah) {
    if (jumlah == null) return '-';

    final nilai = (jumlah as num).toDouble();

    if (nilai == nilai.truncateToDouble()) {
      return nilai.toInt().toString();
    }

    return nilai.toString();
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

  String _labelStatus(dynamic tanggal) {
    if (tanggal == null || tanggal.toString().trim().isEmpty) {
      return 'Tanggal tidak diketahui';
    }
    final status = _statusKedaluwarsa(tanggal);
    if (status == 'Belum mendekati kedaluwarsa') return 'Baik';
    if (status == 'Kedaluwarsa hari ini') return 'Hari ini';
    if (status == 'Segera kedaluwarsa') {
      final date = DateTime.tryParse(
        tanggal.toString().trim().split('T').first,
      );
      if (date != null) {
        final today = DateTime.now();
        final days = DateTime(
          date.year,
          date.month,
          date.day,
        ).difference(DateTime(today.year, today.month, today.day)).inDays;
        return '$days hari lagi';
      }
    }
    return status;
  }

  String _labelKategori(String nama) {
    switch (nama.trim().toLowerCase()) {
      case 'bahan pokok':
        return 'Bahan pokok';
      case 'daging dan ikan':
        return 'Telur & protein';
      case 'sayur':
      case 'buah':
        return 'Sayur & buah';
      case 'susu dan olahan':
      case 'minuman':
        return 'Susu & minuman';
      case 'makanan siap saji':
        return 'Makanan siap saji';
      default:
        return nama;
    }
  }

  Color _warnaStatus(String status, ColorScheme warna) {
    if (status == 'Kedaluwarsa' ||
        status == 'Kedaluwarsa hari ini' ||
        status == 'Habis') {
      return warna.error;
    }

    if (status == 'Kedaluwarsa hari ini' || status == 'Segera kedaluwarsa') {
      return warna.primary;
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
        title: Text(
          widget.filterPerluPerhatian ? 'Perlu Perhatian' : 'Stok Makanan',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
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
                    const Icon(Icons.error_outline_rounded, size: 44),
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
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final status in ['Semua', 'Tersedia', 'Habis'])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(status),
                              selected: _filterStatus == status,
                              onSelected: (_) =>
                                  setState(() => _filterStatus = status),
                            ),
                          ),
                        const ChoiceChip(
                          label: Text('Segera habis'),
                          selected: false,
                          onSelected: null,
                        ),
                      ],
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Minimum stock belum diatur; filter ini belum tersedia.',
                      style: TextStyle(fontSize: 12),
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
                      ..._kategoriFilter.map((nama) {
                        return DropdownMenuItem(value: nama, child: Text(nama));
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
                      Icon(Icons.inventory_2_outlined, color: warna.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${daftar.length} makanan',
                          style: const TextStyle(fontWeight: FontWeight.w600),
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
                                    fontSize: 17,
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
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                            itemCount: daftar.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = daftar[index];
                              final batches =
                                  item['batches'] as List<Map<String, dynamic>>;
                              final adaBatch = batches.isNotEmpty;

                              final nama =
                                  item['food_name']?.toString() ?? 'Makanan';

                              final kategori = _labelKategori(
                                item['category_name']?.toString() ??
                                    'Tanpa kategori',
                              );

                              final status = adaBatch
                                  ? _statusKedaluwarsa(item['expiry_date'])
                                  : 'Belum ada stok';
                              final statusTampilan = !adaBatch
                                  ? 'Belum ada stok'
                                  : (item['total_quantity'] as num) <= 0
                                  ? 'Habis'
                                  : _labelStatus(item['expiry_date']);
                              final warnaStatus = _warnaStatus(
                                (item['total_quantity'] as num) <= 0 && adaBatch
                                    ? 'Habis'
                                    : status,
                                warna,
                              );

                              return Card(
                                margin: EdgeInsets.zero,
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
                                    padding: const EdgeInsets.all(16),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 48,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            color: warna.primaryContainer,
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.restaurant_rounded,
                                            color: warna.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                nama,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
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
                                              const SizedBox(height: 8),
                                              if (adaBatch) ...[
                                                Text(
                                                  'Jumlah: ${item['quantity_summary']}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ] else
                                                Text(
                                                  'Belum memiliki batch stok',
                                                  style: TextStyle(
                                                    color:
                                                        warna.onSurfaceVariant,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Container(
                                              constraints: const BoxConstraints(
                                                minWidth: 96,
                                              ),
                                              alignment: Alignment.center,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 8,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: warnaStatus.withValues(
                                                  alpha: 0.12,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      AppTheme.controlRadius,
                                                    ),
                                              ),
                                              child: Text(
                                                statusTampilan,
                                                textAlign: TextAlign.center,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: warnaStatus,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            Icon(
                                              Icons.chevron_right_rounded,
                                              color: warna.onSurfaceVariant,
                                            ),
                                          ],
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
