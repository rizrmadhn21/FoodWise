import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../theme/app_theme.dart';

class FoodWasteHistoryScreen extends StatefulWidget {
  const FoodWasteHistoryScreen({super.key});

  @override
  State<FoodWasteHistoryScreen> createState() => _FoodWasteHistoryScreenState();
}

class _FoodWasteHistoryScreenState extends State<FoodWasteHistoryScreen> {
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
      final data = await DatabaseHelper.instance.ambilRiwayatSampahMakanan();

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

    return '$hari ${namaBulan[lokal.month - 1]}';
  }

  String _formatBulan(dynamic nilai) {
    final tanggal = DateTime.tryParse(nilai.toString());
    if (tanggal == null) return 'Tanggal tidak diketahui';

    const namaBulan = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    final lokal = tanggal.toLocal();
    return '${namaBulan[lokal.month - 1]} ${lokal.year}';
  }

  Map<String, List<Map<String, dynamic>>> get _riwayatPerBulan {
    final grup = <String, List<Map<String, dynamic>>>{};
    for (final item in _riwayat) {
      final bulan = _formatBulan(item['wasted_at']);
      grup.putIfAbsent(bulan, () => []).add(item);
    }
    return grup;
  }

  List<double> get _estimasiTersedia => _riwayat
      .map((item) => (item['estimated_loss'] as num?)?.toDouble())
      .whereType<double>()
      .toList();

  double? get _totalKerugian {
    final estimasi = _estimasiTersedia;
    if (estimasi.isEmpty) return null;
    return estimasi.fold<double>(0, (total, nilai) => total + nilai);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Sampah')),
      body: RefreshIndicator(onRefresh: _muatRiwayat, child: _bangunKonten()),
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
      final colors = Theme.of(context).colorScheme;
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          SizedBox(height: 110),
          Icon(Icons.eco_outlined, size: 64, color: colors.onSurfaceVariant),
          const SizedBox(height: 16),
          const Center(
            child: Text(
              'Belum Ada Riwayat Sampah',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'Catatan makanan yang dibuang akan muncul di sini.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    final grupRiwayat = _riwayatPerBulan;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: AppTheme.greenGradient,
            ),
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total estimasi kerugian',
                      style: TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _formatRupiah(_totalKerugian),
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            fontSize: 24,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    if (_estimasiTersedia.length != _riwayat.length) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${_estimasiTersedia.length} dari ${_riwayat.length} '
                        'catatan memiliki data harga.',
                        style: TextStyle(color: Colors.white),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${_riwayat.length} catatan',
                style: TextStyle(color: Colors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        for (final entry in grupRiwayat.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Text(
              entry.key,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          for (final item in entry.value) _kartuRiwayat(item),
        ],
      ],
    );
  }

  Widget _kartuRiwayat(Map<String, dynamic> item) {
    final catatan = item['notes']?.toString().trim() ?? '';
    final tema = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: tema.colorScheme.primaryContainer,
                  child: Icon(
                    Icons.recycling_rounded,
                    color: tema.colorScheme.primary,
                  ),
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
                      Text(item['reason']?.toString() ?? '-'),
                      const SizedBox(height: 8),
                      Text(
                        '${_formatJumlah(item['quantity'])} ${item['unit']} '
                        '• ${_formatTanggal(item['wasted_at'])}',
                        style: TextStyle(
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _formatRupiah(item['estimated_loss']),
                      style: tema.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.end,
                    ),
                    TextButton(onPressed: null, child: const Text('Detail')),
                  ],
                ),
              ],
            ),
            if (catatan.isNotEmpty) ...[
              const Divider(height: 20),
              _barisInfo(Icons.notes_rounded, 'Catatan', catatan),
            ],
          ],
        ),
      ),
    );
  }

  Widget _barisInfo(IconData ikon, String label, String nilai) {
    final mutedColor = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(ikon, size: 18, color: mutedColor),
        const SizedBox(width: 8),
        SizedBox(
          width: 78,
          child: Text(label, style: TextStyle(color: mutedColor)),
        ),
        Expanded(child: Text(nilai)),
      ],
    );
  }
}
