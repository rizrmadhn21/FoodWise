
import 'package:flutter/material.dart';

import '../database/database_helper.dart';

class FoodWasteHistoryScreen extends StatefulWidget {
  const FoodWasteHistoryScreen({super.key});

  @override
  State<FoodWasteHistoryScreen> createState() =>
      _FoodWasteHistoryScreenState();
}

class _FoodWasteHistoryScreenState
    extends State<FoodWasteHistoryScreen> {
  List<Map<String, dynamic>> _riwayat = [];
  bool _memuat = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muatRiwayat();
  }

  Future<void> _muatRiwayat() async {
    setState(() {
      _memuat = true;
      _error = null;
    });

    try {
      final data = await DatabaseHelper.instance
          .ambilRiwayatSampahMakanan();

      if (!mounted) return;

      setState(() {
        _riwayat = data;
        _memuat = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Gagal memuat riwayat sampah makanan.';
        _memuat = false;
      });
    }
  }

  String _formatJumlah(dynamic nilai) {
    final jumlah = (nilai as num).toDouble();

    if (jumlah == jumlah.roundToDouble()) {
      return jumlah.toInt().toString();
    }

    return jumlah.toString();
  }

  String _formatRupiah(dynamic nilai) {
    if (nilai == null) return 'Tidak tersedia';

    final angka = (nilai as num).toDouble();
    final bulat = angka.round();
    final teks = bulat.toString();
    final hasil = StringBuffer();

    for (int i = 0; i < teks.length; i++) {
      if (i > 0 && (teks.length - i) % 3 == 0) {
        hasil.write('.');
      }
      hasil.write(teks[i]);
    }

    return 'Rp$hasil';
  }

  String _formatTanggal(dynamic nilai) {
    final tanggal = DateTime.tryParse(nilai.toString());

    if (tanggal == null) return '-';

    final lokal = tanggal.toLocal();
    final hari = lokal.day.toString().padLeft(2, '0');

    const namaBulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    final jam = lokal.hour.toString().padLeft(2, '0');
    final menit = lokal.minute.toString().padLeft(2, '0');

    return '$hari ${namaBulan[lokal.month - 1]} '
        '${lokal.year}, $jam:$menit';
  }

  double get _totalKerugian {
    return _riwayat.fold<double>(
      0,
      (total, item) =>
          total + ((item['estimated_loss'] as num?)?.toDouble() ?? 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Sampah Makanan'),
      ),
      body: RefreshIndicator(
        onRefresh: _muatRiwayat,
        child: _bangunKonten(),
      ),
    );
  }

  Widget _bangunKonten() {
    if (_memuat) {
      return ListView(
        physics: AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: 240),
          Center(child: CircularProgressIndicator()),
        ],
      );
    }

    if (_error != null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 100),
          const Icon(Icons.error_outline, size: 48),
          const SizedBox(height: 12),
          Center(child: Text(_error!)),
          const SizedBox(height: 12),
          Center(
            child: FilledButton(
              onPressed: _muatRiwayat,
              child: const Text('Coba Lagi'),
            ),
          ),
        ],
      );
    }

    if (_riwayat.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: const [
          SizedBox(height: 110),
          Icon(
            Icons.eco_outlined,
            size: 64,
            color: Colors.grey,
          ),
          SizedBox(height: 16),
          Center(
            child: Text(
              'Belum Ada Riwayat Sampah',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          SizedBox(height: 8),
          Center(
            child: Text(
              'Catatan makanan yang dibuang akan muncul di sini.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    color: Theme.of(context)
                        .colorScheme
                        .onPrimaryContainer,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Total Catatan Sampah'),
                      const SizedBox(height: 4),
                      Text(
                        '${_riwayat.length} catatan',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Estimasi Total Kerugian'),
                const SizedBox(height: 4),
                Text(
                  _formatRupiah(_totalKerugian),
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Jumlah ini menjumlahkan kerugian yang '
                  'memiliki data harga.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Daftar Riwayat',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 8),
        for (final item in _riwayat) _kartuRiwayat(item),
      ],
    );
  }

  Widget _kartuRiwayat(Map<String, dynamic> item) {
    final catatan = item['notes']?.toString().trim() ?? '';
    final tema = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.recycling_outlined,
                  color: tema.colorScheme.primary,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['food_name']?.toString() ?? 'Makanan',
                        style: tema.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_formatJumlah(item['quantity'])} '
                        '${item['unit']} dibuang',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            _barisInfo(
              Icons.info_outline,
              'Alasan',
              item['reason']?.toString() ?? '-',
            ),
            const SizedBox(height: 10),
            _barisInfo(
              Icons.calendar_today_outlined,
              'Tanggal',
              _formatTanggal(item['wasted_at']),
            ),
            const SizedBox(height: 10),
            _barisInfo(
              Icons.payments_outlined,
              'Kerugian',
              _formatRupiah(item['estimated_loss']),
            ),
            if (catatan.isNotEmpty) ...[
              const SizedBox(height: 10),
              _barisInfo(
                Icons.notes_rounded,
                'Catatan',
                catatan,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _barisInfo(
    IconData ikon,
    String label,
    String nilai,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(ikon, size: 18, color: Colors.grey),
        const SizedBox(width: 8),
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: const TextStyle(color: Colors.grey),
          ),
        ),
        Expanded(child: Text(nilai)),
      ],
    );
  }
}
