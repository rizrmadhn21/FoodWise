import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../services/food_ai_service.dart';
import 'add_food_screen.dart';

class AIScanResultScreen extends StatefulWidget {
  const AIScanResultScreen({super.key, required this.result});

  final FoodAIResult result;

  @override
  State<AIScanResultScreen> createState() => _AIScanResultScreenState();
}

class _AIScanResultScreenState extends State<AIScanResultScreen> {
  List<Map<String, dynamic>> _kategoriSumber = [];
  bool _memuatKategori = true;

  static const Map<String, List<String>> _pemetaanKategori = {
    'Bahan pokok': ['Bahan Pokok'],
    'Telur & protein': ['Daging dan Ikan'],
    'Sayur & buah': ['Sayur', 'Buah'],
    'Susu & minuman': ['Susu dan Olahan', 'Minuman'],
    'Roti & bakery': ['Roti & bakery'],
    'Makanan siap saji': ['Makanan Siap Saji'],
    'Bumbu dapur': ['Bumbu dapur'],
  };

  @override
  void initState() {
    super.initState();
    _ambilKategori();
  }

  Future<void> _ambilKategori() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final hasil = await db.query('food_categories', orderBy: 'id ASC');

      if (!mounted) return;

      setState(() {
        _kategoriSumber = hasil;
        _memuatKategori = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _memuatKategori = false;
      });
    }
  }

  Future<Map<String, dynamic>?> _pilihKategori(FoodAIItem item) async {
    final namaKategori = _pemetaanKategori[item.categorySuggestion];

    final kandidat = namaKategori == null
        ? _kategoriSumber
        : _kategoriSumber.where((kategori) {
            return namaKategori.any(
              (nama) =>
                  nama.toLowerCase() ==
                  kategori['name'].toString().trim().toLowerCase(),
            );
          }).toList();

    if (kandidat.isEmpty) {
      if (!mounted) return null;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kategori belum tersedia. Periksa kategori di aplikasi.',
          ),
        ),
      );
      return null;
    }

    if (kandidat.length == 1) {
      return kandidat.first;
    }

    if (!mounted) return null;

    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pilih kategori makanan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: kandidat.map((kategori) {
            return ListTile(
              title: Text(kategori['name'].toString()),
              onTap: () {
                Navigator.pop(dialogContext, kategori);
              },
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

  Future<void> _tambahKeStok(FoodAIItem item) async {
    if (_memuatKategori) return;

    final kategori = await _pilihKategori(item);

    if (kategori == null || !mounted) return;

    final berhasil = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AddFoodScreen(kategori: kategori, namaMakananAwal: item.name),
      ),
    );

    if (berhasil == true && mounted) {
      Navigator.pop(context, true);
    }
  }

  Widget _buildHasil(FoodAIItem item, int index) {
    final theme = Theme.of(context);
    final warna = theme.colorScheme;
    final confidence = (item.confidence * 100).round();

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: warna.primaryContainer,
                  child: Text('${index + 1}'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Kategori AI: ${item.categorySuggestion}',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Tingkat keyakinan AI: $confidence%',
              style: theme.textTheme.bodySmall?.copyWith(
                color: confidence < 65 ? warna.error : warna.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (confidence < 65) ...[
              const SizedBox(height: 8),
              Text(
                'Identifikasi belum meyakinkan. Periksa nama makanan '
                'sebelum menambahkannya.',
                style: theme.textTheme.bodySmall?.copyWith(color: warna.error),
              ),
            ],
            if (item.visibleCondition.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Kondisi yang terlihat', style: theme.textTheme.labelLarge),
              const SizedBox(height: 4),
              Text(item.visibleCondition),
            ],
            if (item.storageAdvice.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Saran penyimpanan', style: theme.textTheme.labelLarge),
              const SizedBox(height: 4),
              Text(item.storageAdvice),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _memuatKategori ? null : () => _tambahKeStok(item),
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('Tambah ke Stok'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hasil Identifikasi AI'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Icon(
              Icons.auto_awesome,
              size: 44,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Hasil Analisis Makanan',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.result.message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            if (!widget.result.isFoodRelated)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Icon(Icons.info_outline, size: 40),
                      SizedBox(height: 12),
                      Text(
                        'Foto tidak teridentifikasi sebagai bahan makanan '
                        'yang sesuai dengan ruang lingkup FoodWise.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else if (widget.result.items.isEmpty)
              const Center(
                child: Text('Tidak ada bahan makanan yang berhasil dikenali.'),
              )
            else ...[
              const Text(
                'Periksa hasil identifikasi sebelum menambahkannya ke stok.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              if (_memuatKategori)
                const Center(child: CircularProgressIndicator())
              else
                ...widget.result.items.indexed.map(
                  (entry) => _buildHasil(entry.$2, entry.$1),
                ),
            ],
            const SizedBox(height: 12),
            Text(
              'Catatan: kondisi dan keamanan makanan tidak dapat '
              'dipastikan hanya dari foto.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
