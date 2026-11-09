
import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import 'food_category_detail_screen.dart';

class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  List<Map<String, dynamic>> _kategori = [];
  bool _memuat = true;
  String? _error;

  final List<IconData> _ikonKategori = [
    Icons.rice_bowl_rounded,
    Icons.egg_alt_rounded,
    Icons.set_meal_rounded,
    Icons.eco_rounded,
    Icons.local_drink_rounded,
    Icons.bakery_dining_rounded,
    Icons.fastfood_rounded,
    Icons.kitchen_rounded,
  ];

  @override
  void initState() {
    super.initState();
    _ambilKategori();
  }

  Future<void> _ambilKategori() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final hasil = await db.query(
        'food_categories',
        orderBy: 'id ASC',
      );

      if (!mounted) return;

      setState(() {
        _kategori = hasil;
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

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Kategori Makanan',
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
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                        ),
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
                  child: _kategori.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 180),
                            Center(
                              child: Text('Belum ada kategori makanan.'),
                            ),
                          ],
                        )
                      : GridView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(20),
                          itemCount: _kategori.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 14,
                            mainAxisSpacing: 14,
                            childAspectRatio: 0.95,
                          ),
                          itemBuilder: (context, index) {
                            final item = _kategori[index];
                            final nama = item['name']?.toString() ??
                                'Kategori ${index + 1}';

                            final ikon = _ikonKategori[
                                index % _ikonKategori.length];

                            return Card(
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => FoodCategoryDetailScreen(
                                        kategori: item,
                                      ),
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        width: 62,
                                        height: 62,
                                        decoration: BoxDecoration(
                                          color: warna.primaryContainer,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Icon(
                                          ikon,
                                          size: 32,
                                          color: warna.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Text(
                                        nama,
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
