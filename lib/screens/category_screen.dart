import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../theme/app_theme.dart';
import 'food_category_detail_screen.dart';

class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  static const List<_KategoriFigma> _urutanKategori = [
    _KategoriFigma('Bahan pokok', '🌾', ['Bahan Pokok']),
    _KategoriFigma('Telur & protein', '🥚', ['Daging dan Ikan']),
    _KategoriFigma('Sayur & buah', '🥬', ['Sayur', 'Buah']),
    _KategoriFigma('Susu & minuman', '🥛', ['Susu dan Olahan', 'Minuman']),
    _KategoriFigma('Roti & bakery', '🍞', ['Roti & bakery']),
    _KategoriFigma('Makanan siap saji', '🍱', ['Makanan Siap Saji']),
    _KategoriFigma('Bumbu dapur', '🧂', ['Bumbu dapur']),
    _KategoriFigma('Lainnya', '···', ['Lainnya']),
  ];

  List<Map<String, dynamic>> _kategoriTampilan = [];
  bool _memuat = true;
  String? _error;
  String _pencarian = '';

  @override
  void initState() {
    super.initState();
    _ambilKategori();
  }

  Future<void> _ambilKategori() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final sumber = await db.query('food_categories', orderBy: 'id ASC');
      final semuaMakanan = await db.rawQuery('''
        SELECT category_id, name
        FROM food_items
        WHERE is_archived = 0
      ''');
      final jumlahPerKategori = <int, int>{};
      final namaMakananPerKategori = <int, List<String>>{};
      for (final row in semuaMakanan) {
        final id = row['category_id'];
        if (id is int) {
          jumlahPerKategori.update(
            id,
            (jumlah) => jumlah + 1,
            ifAbsent: () => 1,
          );
          namaMakananPerKategori
              .putIfAbsent(id, () => [])
              .add(row['name'].toString());
        }
      }

      final byName = <String, Map<String, dynamic>>{
        for (final row in sumber)
          row['name'].toString().trim().toLowerCase(): row,
      };
      final terpakai = <int>{};
      final hasil = <Map<String, dynamic>>[];

      for (final kategori in _urutanKategori) {
        final kategoriSumber = <Map<String, dynamic>>[];
        for (final nama in kategori.namaSumber) {
          final row = byName[nama.toLowerCase()];
          if (row != null) {
            kategoriSumber.add(row);
            terpakai.add(row['id'] as int);
          }
        }

        if (kategori.nama == 'Lainnya') {
          kategoriSumber.addAll(
            sumber.where((row) => !terpakai.contains(row['id'] as int)),
          );
        }

        final ids = kategoriSumber.map((row) => row['id'] as int).toList();
        hasil.add({
          'id': ids.isEmpty ? null : ids.first,
          'name': kategori.nama,
          'emoji': kategori.emoji,
          'category_ids': ids,
          'source_categories': kategoriSumber,
          'food_count': ids.fold<int>(
            0,
            (total, id) => total + (jumlahPerKategori[id] ?? 0),
          ),
          'food_names': ids
              .expand((id) => namaMakananPerKategori[id] ?? const <String>[])
              .toList(),
        });
      }

      if (!mounted) return;
      setState(() {
        _kategoriTampilan = hasil;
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

  List<Map<String, dynamic>> get _kategoriTersaring {
    final query = _pencarian.trim().toLowerCase();
    if (query.isEmpty) return _kategoriTampilan;
    return _kategoriTampilan.where((kategori) {
      if (kategori['name'].toString().toLowerCase().contains(query)) {
        return true;
      }
      return (kategori['source_categories'] as List<Map<String, dynamic>>).any(
            (source) => source['name'].toString().toLowerCase().contains(query),
          ) ||
          (kategori['food_names'] as List<String>).any(
            (name) => name.toLowerCase().contains(query),
          );
    }).toList();
  }

  Future<void> _bukaKategori(Map<String, dynamic> kategori) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodCategoryDetailScreen(kategori: kategori),
      ),
    );
    if (mounted) await _ambilKategori();
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Kategori',
          style: TextStyle(fontWeight: FontWeight.bold),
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
                    const Icon(Icons.error_outline_rounded, size: 48),
                    const SizedBox(height: 12),
                    const Text('Kategori gagal dimuat.'),
                    const SizedBox(height: 8),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () {
                        setState(() => _memuat = true);
                        _ambilKategori();
                      },
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _ambilKategori,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    sliver: SliverToBoxAdapter(
                      child: TextField(
                        onChanged: (value) =>
                            setState(() => _pencarian = value),
                        decoration: InputDecoration(
                          hintText: 'Cari kategori atau makanan',
                          prefixIcon: const Icon(Icons.search_rounded),
                          filled: true,
                          fillColor: warna.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppTheme.controlRadius,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppTheme.controlRadius,
                            ),
                            borderSide: BorderSide(color: warna.outlineVariant),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 10),
                      child: Text(
                        'Semua kategori',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  if (_kategoriTersaring.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: Text('Kategori tidak ditemukan.')),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 112),
                      sliver: SliverGrid.builder(
                        itemCount: _kategoriTersaring.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 1.02,
                            ),
                        itemBuilder: (context, index) {
                          final item = _kategoriTersaring[index];
                          return Card(
                            color: warna.surface,
                            shape: RoundedRectangleBorder(
                              side: BorderSide(color: warna.outlineVariant),
                              borderRadius: BorderRadius.circular(
                                AppTheme.cardRadius,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => _bukaKategori(item),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 56,
                                      height: 56,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: warna.primaryContainer,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        item['emoji'] as String,
                                        style: const TextStyle(fontSize: 23),
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      item['name'] as String,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${item['food_count']} item',
                                            style: TextStyle(
                                              color: warna.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                        Icon(
                                          Icons.chevron_right,
                                          color: warna.primary,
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
                ],
              ),
            ),
    );
  }
}

class _KategoriFigma {
  final String nama;
  final String emoji;
  final List<String> namaSumber;

  const _KategoriFigma(this.nama, this.emoji, this.namaSumber);
}
