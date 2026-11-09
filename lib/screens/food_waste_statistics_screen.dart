
import 'package:flutter/material.dart';

import '../database/database_helper.dart';

class FoodWasteStatisticsScreen extends StatefulWidget {
  const FoodWasteStatisticsScreen({super.key});

  @override
  State<FoodWasteStatisticsScreen> createState() =>
      _FoodWasteStatisticsScreenState();
}

class _FoodWasteStatisticsScreenState
    extends State<FoodWasteStatisticsScreen> {
  bool _tujuhHari = true;
  bool _memuat = true;
  String? _error;

  Map<String, dynamic> _ringkasan = {};
  List<Map<String, dynamic>> _statistikAlasan = [];

  @override
  void initState() {
    super.initState();
    _muatStatistik();
  }

  
  Future<void> _muatStatistik() async {
    setState(() {
      _memuat = true;
      _error = null;
    });

    try {
      final dariTanggal = _tujuhHari
          ? DateTime.now().subtract(const Duration(days: 7))
          : null;

      final ringkasan = await DatabaseHelper.instance
          .ambilStatistikSampahMakanan(
        dariTanggal: dariTanggal,
      );

      final statistikAlasan = await DatabaseHelper.instance
          .ambilStatistikAlasanSampah(
        dariTanggal: dariTanggal,
      );

      if (!mounted) return;

      setState(() {
        _ringkasan = ringkasan;
        _statistikAlasan = statistikAlasan;
        _memuat = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Gagal memuat statistik sampah makanan.';
        _memuat = false;
      });
    }
  }

  String _formatAngka(dynamic nilai) {
    final angka = (nilai as num?)?.toDouble() ?? 0;

    if (angka == angka.roundToDouble()) {
      return angka.toInt().toString();
    }

    return angka.toStringAsFixed(2);
  }

  String _formatRupiah(dynamic nilai) {
    final angka = ((nilai as num?)?.toDouble() ?? 0).round();
    final teks = angka.toString();
    final hasil = StringBuffer();

    for (int i = 0; i < teks.length; i++) {
      if (i > 0 && (teks.length - i) % 3 == 0) {
        hasil.write('.');
      }
      hasil.write(teks[i]);
    }

    return 'Rp$hasil';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistik Sampah'),
      ),
      body: RefreshIndicator(
        onRefresh: _muatStatistik,
        child: _bangunKonten(),
      ),
    );
  }

  Widget _bangunKonten() {
    if (_memuat) {
      return  ListView(
        physics: AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: 220),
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
              onPressed: _muatStatistik,
              child: const Text('Coba Lagi'),
            ),
          ),
        ],
      );
    }

    final totalCatatan =
        (_ringkasan['total_catatan'] as num?)?.toInt() ?? 0;
    final catatanDenganHarga =
        (_ringkasan['catatan_dengan_harga'] as num?)?.toInt() ?? 0;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: true,
              label: Text('7 Hari Terakhir'),
              icon: Icon(Icons.date_range_rounded),
            ),
            ButtonSegment(
              value: false,
              label: Text('Semua Waktu'),
              icon: Icon(Icons.history_rounded),
            ),
          ],
          selected: {_tujuhHari},
          onSelectionChanged: (pilihan) async {
            setState(() => _tujuhHari = pilihan.first);
            await _muatStatistik();
          },
        ),
        const SizedBox(height: 16),
        _kartuRingkasan(
          ikon: Icons.delete_outline_rounded,
          judul: 'Total Catatan Sampah',
          nilai: '$totalCatatan catatan',
          keterangan: 'Jumlah pencatatan makanan terbuang',
        ),
        const SizedBox(height: 12),
        _kartuRingkasan(
          ikon: Icons.payments_outlined,
          judul: 'Estimasi Total Kerugian',
          nilai: _formatRupiah(_ringkasan['total_kerugian']),
          keterangan:
              '$catatanDenganHarga dari $totalCatatan catatan memiliki data harga',
        ),
        const SizedBox(height: 20),
        Text(
          'Alasan Pemborosan',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 8),
        if (_statistikAlasan.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(Icons.eco_outlined, size: 42),
                  SizedBox(height: 8),
                  Text('Belum ada data pada periode ini.'),
                ],
              ),
            ),
          )
        else
          ..._statistikAlasan.map(_kartuAlasan),
        const SizedBox(height: 16),
        Text(
          'Statistik dihitung dari catatan sampah makanan yang tersimpan '
          'di perangkat ini. Total kerugian hanya mencakup catatan '
          'yang memiliki data harga.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _kartuRingkasan({
    required IconData ikon,
    required String judul,
    required String nilai,
    required String keterangan,
  }) {
    final tema = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tema.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                ikon,
                color: tema.colorScheme.onPrimaryContainer,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(judul),
                  const SizedBox(height: 4),
                  Text(
                    nilai,
                    style: tema.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    keterangan,
                    style: tema.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kartuAlasan(Map<String, dynamic> item) {
    final tema = Theme.of(context);
    final jumlahCatatan =
        (item['total_catatan'] as num?)?.toInt() ?? 0;
    final alasan = item['reason']?.toString() ?? 'Lainnya';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: tema.colorScheme.primaryContainer,
          child: Icon(
            Icons.info_outline_rounded,
            color: tema.colorScheme.onPrimaryContainer,
          ),
        ),
        title: Text(alasan),
        subtitle: Text(
          'Total kuantitas: ${_formatAngka(item['total_jumlah'])}',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$jumlahCatatan',
              style: tema.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Text(
              'catatan',
              style: TextStyle(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
