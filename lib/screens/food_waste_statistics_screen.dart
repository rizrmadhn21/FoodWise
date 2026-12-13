import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../theme/app_theme.dart';

enum _PeriodeStatistik { tujuhHari, tigaPuluhHari, semuaWaktu }

class _CatatanSampahStatistik {
  const _CatatanSampahStatistik({
    required this.tanggal,
    required this.alasan,
    required this.kerugian,
  });

  final DateTime tanggal;
  final String alasan;
  final double? kerugian;
}

class _KategoriAlasan {
  const _KategoriAlasan(this.nama);

  final String nama;
}

class _TitikTren {
  const _TitikTren(this.tanggal, this.label, this.jumlah);

  final DateTime tanggal;
  final String label;
  final int jumlah;
}

class FoodWasteStatisticsScreen extends StatefulWidget {
  const FoodWasteStatisticsScreen({super.key});

  @override
  State<FoodWasteStatisticsScreen> createState() =>
      _FoodWasteStatisticsScreenState();
}

class _FoodWasteStatisticsScreenState extends State<FoodWasteStatisticsScreen> {
  static const List<_KategoriAlasan> _kategoriAlasan = [
    _KategoriAlasan('Basi atau rusak'),
    _KategoriAlasan('Kedaluwarsa'),
    _KategoriAlasan('Berbau atau berubah warna'),
    _KategoriAlasan('Lainnya'),
  ];

  _PeriodeStatistik _periode = _PeriodeStatistik.tujuhHari;
  bool _memuat = true;
  String? _error;
  List<_CatatanSampahStatistik> _catatan = [];

  @override
  void initState() {
    super.initState();
    _muatStatistik();
  }

  DateTime? _tanggalCatatan(Map<String, dynamic> baris) {
    final tanggalSampah = DateTime.tryParse(
      baris['wasted_at']?.toString() ?? '',
    );
    final tanggalBuat = DateTime.tryParse(
      baris['created_at']?.toString() ?? '',
    );
    return (tanggalSampah ?? tanggalBuat)?.toLocal();
  }

  Future<void> _muatStatistik() async {
    setState(() {
      _memuat = true;
      _error = null;
    });

    try {
      final baris = await DatabaseHelper.instance
          .ambilCatatanUntukStatistikSampah();
      final hariIni = _awalHari(DateTime.now());
      final jumlahHari = switch (_periode) {
        _PeriodeStatistik.tujuhHari => 7,
        _PeriodeStatistik.tigaPuluhHari => 30,
        _PeriodeStatistik.semuaWaktu => null,
      };
      final awalPeriode = jumlahHari == null
          ? null
          : hariIni.subtract(Duration(days: jumlahHari - 1));
      final akhirPeriode = hariIni.add(const Duration(days: 1));
      final catatan = <_CatatanSampahStatistik>[];

      for (final data in baris) {
        final tanggal = _tanggalCatatan(data);
        if (tanggal == null) continue;

        final tanggalLokal = _awalHari(tanggal);
        if (awalPeriode != null &&
            (tanggalLokal.isBefore(awalPeriode) ||
                !tanggalLokal.isBefore(akhirPeriode))) {
          continue;
        }

        final kerugian = (data['estimated_loss'] as num?)?.toDouble();
        catatan.add(
          _CatatanSampahStatistik(
            tanggal: tanggalLokal,
            alasan: data['reason']?.toString() ?? 'Lainnya',
            kerugian: kerugian != null && kerugian.isFinite ? kerugian : null,
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _catatan = catatan;
        _memuat = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat statistik sampah makanan.';
        _memuat = false;
      });
    }
  }

  DateTime _awalHari(DateTime tanggal) =>
      DateTime(tanggal.year, tanggal.month, tanggal.day);

  int get _totalCatatan => _catatan.length;

  int get _catatanDenganHarga =>
      _catatan.where((catatan) => catatan.kerugian != null).length;

  double? get _totalKerugian {
    if (_catatanDenganHarga == 0) return null;
    return _catatan.fold<double>(
      0,
      (total, catatan) => total + (catatan.kerugian ?? 0),
    );
  }

  String _formatRupiah(double? nilai) {
    if (nilai == null) return 'Tidak tersedia';

    final angka = nilai.round().toString();
    final hasil = StringBuffer('Rp');
    for (var index = 0; index < angka.length; index++) {
      if (index > 0 && (angka.length - index) % 3 == 0) {
        hasil.write('.');
      }
      hasil.write(angka[index]);
    }
    return hasil.toString();
  }

  String _alasanTerstandardisasi(String alasan) {
    final teks = alasan.trim().toLowerCase();
    if (teks.contains('kedaluwarsa')) return 'Kedaluwarsa';
    if (teks.contains('basi') || teks.contains('rusak')) {
      return 'Basi atau rusak';
    }
    if (teks.contains('berbau') || teks.contains('berubah warna')) {
      return 'Berbau atau berubah warna';
    }
    return 'Lainnya';
  }

  Map<String, int> get _jumlahPerAlasan {
    final jumlah = {for (final kategori in _kategoriAlasan) kategori.nama: 0};
    for (final catatan in _catatan) {
      final kategori = _alasanTerstandardisasi(catatan.alasan);
      jumlah[kategori] = (jumlah[kategori] ?? 0) + 1;
    }
    return jumlah;
  }

  Map<String, int> _hitungPersentase(Map<String, int> jumlah) {
    if (_totalCatatan == 0) {
      return {for (final kategori in _kategoriAlasan) kategori.nama: 0};
    }

    final hasil = <String, int>{};
    final sisa = <({String nama, double pecahan})>[];
    var totalBulat = 0;

    for (final kategori in _kategoriAlasan) {
      final exact = (jumlah[kategori.nama] ?? 0) * 100 / _totalCatatan;
      final bulat = exact.floor();
      hasil[kategori.nama] = bulat;
      totalBulat += bulat;
      sisa.add((nama: kategori.nama, pecahan: exact - bulat));
    }

    sisa.sort((a, b) => b.pecahan.compareTo(a.pecahan));
    for (var index = 0; index < 100 - totalBulat; index++) {
      final nama = sisa[index % sisa.length].nama;
      hasil[nama] = (hasil[nama] ?? 0) + 1;
    }
    return hasil;
  }

  List<Color> _warnaAlasan(bool gelap) => gelap
      ? const [
          Color(0xFF81C784),
          Color(0xFF4DB6AC),
          Color(0xFFFFD166),
          Color(0xFF90A4AE),
        ]
      : const [
          Color(0xFF2E7D32),
          Color(0xFF4F8A7B),
          Color(0xFFC58A22),
          Color(0xFF78909C),
        ];

  List<_TitikTren> _buatTren() {
    if (_catatan.isEmpty) return [];

    if (_periode != _PeriodeStatistik.semuaWaktu) {
      final hariIni = _awalHari(DateTime.now());
      final banyakHari = _periode == _PeriodeStatistik.tujuhHari ? 7 : 30;
      final awal = hariIni.subtract(Duration(days: banyakHari - 1));
      final jumlahPerHari = <String, int>{};
      for (final catatan in _catatan) {
        final kunci = _kunciTanggal(catatan.tanggal);
        jumlahPerHari[kunci] = (jumlahPerHari[kunci] ?? 0) + 1;
      }

      return List.generate(banyakHari, (index) {
        final tanggal = awal.add(Duration(days: index));
        final label = _periode == _PeriodeStatistik.tujuhHari
            ? _namaHariSingkat(tanggal.weekday)
            : '${tanggal.day}/${tanggal.month}';
        return _TitikTren(
          tanggal,
          label,
          jumlahPerHari[_kunciTanggal(tanggal)] ?? 0,
        );
      });
    }

    final terurut = [..._catatan]
      ..sort((a, b) => a.tanggal.compareTo(b.tanggal));
    final tanggalAwal = terurut.first.tanggal;
    final tanggalAkhir = terurut.last.tanggal;
    final rentangHari = _selisihHari(tanggalAwal, tanggalAkhir) + 1;

    if (rentangHari <= 31) {
      final jumlahPerHari = <String, int>{};
      for (final catatan in terurut) {
        final key = _kunciTanggal(catatan.tanggal);
        jumlahPerHari[key] = (jumlahPerHari[key] ?? 0) + 1;
      }
      final hasil = <_TitikTren>[];
      for (
        var tanggal = tanggalAwal;
        !tanggal.isAfter(tanggalAkhir);
        tanggal = tanggal.add(const Duration(days: 1))
      ) {
        hasil.add(
          _TitikTren(
            tanggal,
            '${tanggal.day}/${tanggal.month}',
            jumlahPerHari[_kunciTanggal(tanggal)] ?? 0,
          ),
        );
      }
      return hasil;
    }

    if (rentangHari <= 180) {
      final awalMinggu = _awalMinggu(tanggalAwal);
      final akhirMinggu = _awalMinggu(tanggalAkhir);
      final jumlahPerMinggu = <String, int>{};
      for (final catatan in terurut) {
        final minggu = _awalMinggu(catatan.tanggal);
        final key = _kunciTanggal(minggu);
        jumlahPerMinggu[key] = (jumlahPerMinggu[key] ?? 0) + 1;
      }
      final hasil = <_TitikTren>[];
      for (
        var minggu = awalMinggu;
        !minggu.isAfter(akhirMinggu);
        minggu = minggu.add(const Duration(days: 7))
      ) {
        hasil.add(
          _TitikTren(
            minggu,
            '${minggu.day}/${minggu.month}',
            jumlahPerMinggu[_kunciTanggal(minggu)] ?? 0,
          ),
        );
      }
      return hasil;
    }

    final awalBulan = DateTime(tanggalAwal.year, tanggalAwal.month);
    final akhirBulan = DateTime(tanggalAkhir.year, tanggalAkhir.month);
    final jumlahPerBulan = <String, int>{};
    for (final catatan in terurut) {
      final bulan = DateTime(catatan.tanggal.year, catatan.tanggal.month);
      final key = _kunciBulan(bulan);
      jumlahPerBulan[key] = (jumlahPerBulan[key] ?? 0) + 1;
    }
    final hasil = <_TitikTren>[];
    for (
      var bulan = awalBulan;
      !bulan.isAfter(akhirBulan);
      bulan = DateTime(bulan.year, bulan.month + 1)
    ) {
      hasil.add(
        _TitikTren(
          bulan,
          _namaBulanSingkat(bulan.month),
          jumlahPerBulan[_kunciBulan(bulan)] ?? 0,
        ),
      );
    }
    return hasil;
  }

  DateTime _awalMinggu(DateTime tanggal) {
    final selisih = (tanggal.weekday + 6) % 7;
    return DateTime(tanggal.year, tanggal.month, tanggal.day - selisih);
  }

  int _selisihHari(DateTime awal, DateTime akhir) {
    final awalUtc = DateTime.utc(awal.year, awal.month, awal.day);
    final akhirUtc = DateTime.utc(akhir.year, akhir.month, akhir.day);
    return akhirUtc.difference(awalUtc).inDays;
  }

  String _kunciTanggal(DateTime tanggal) =>
      '${tanggal.year}-${tanggal.month}-${tanggal.day}';

  String _kunciBulan(DateTime tanggal) => '${tanggal.year}-${tanggal.month}';

  String _namaHariSingkat(int hari) =>
      const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'][hari - 1];

  String _namaBulanSingkat(int bulan) => const [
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
  ][bulan - 1];

  String _labelTanggalTren(_TitikTren titik) {
    if (_periode == _PeriodeStatistik.semuaWaktu) {
      final banyakHari = _catatan.isEmpty
          ? 0
          : _selisihHari(
                  _catatan
                      .map((catatan) => catatan.tanggal)
                      .reduce((a, b) => a.isBefore(b) ? a : b),
                  _catatan
                      .map((catatan) => catatan.tanggal)
                      .reduce((a, b) => a.isAfter(b) ? a : b),
                ) +
                1;
      if (banyakHari > 180) {
        return '${titik.label} ${titik.tanggal.year}';
      }
    }
    return titik.label;
  }

  Future<void> _ubahPeriode(Set<_PeriodeStatistik> pilihan) async {
    if (pilihan.isEmpty || pilihan.first == _periode) return;
    setState(() => _periode = pilihan.first);
    await _muatStatistik();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Statistik Sampah')),
      body: RefreshIndicator(onRefresh: _muatStatistik, child: _bangunKonten()),
    );
  }

  Widget _bangunKonten() {
    if (_memuat) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 200),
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
          const Icon(Icons.error_outline_rounded, size: 48),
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

    final jumlahAlasan = _jumlahPerAlasan;
    final persentaseAlasan = _hitungPersentase(jumlahAlasan);
    final tren = _buatTren();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(
          'Pantau kebiasaan pemborosan makananmu.',
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        SegmentedButton<_PeriodeStatistik>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: _PeriodeStatistik.tujuhHari,
              label: Text('7 Hari'),
            ),
            ButtonSegment(
              value: _PeriodeStatistik.tigaPuluhHari,
              label: Text('30 Hari'),
            ),
            ButtonSegment(
              value: _PeriodeStatistik.semuaWaktu,
              label: Text('Semua Waktu'),
            ),
          ],
          selected: {_periode},
          onSelectionChanged: _ubahPeriode,
        ),
        const SizedBox(height: 16),
        _bagianRingkasan(),
        const SizedBox(height: 20),
        _bagianTren(tren),
        const SizedBox(height: 20),
        _bagianAlasan(jumlahAlasan, persentaseAlasan),
        const SizedBox(height: 20),
        _bagianInsight(jumlahAlasan, persentaseAlasan),
        const SizedBox(height: 16),
        _keteranganData(),
      ],
    );
  }

  Widget _bagianRingkasan() {
    final gelap = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        return GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: constraints.maxWidth < 340 ? 0.88 : 0.98,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _kartuRingkasan(
              ikon: Icons.delete_outline_rounded,
              judul: 'Total catatan sampah',
              nilai: '$_totalCatatan',
              keterangan: 'catatan pada periode ini',
              warnaKartu: gelap
                  ? const Color(0xFF173A2C)
                  : const Color(0xFFE7F4EB),
              warnaAksen: gelap
                  ? const Color(0xFF81CFA8)
                  : const Color(0xFF36A878),
            ),
            _kartuRingkasan(
              ikon: Icons.payments_outlined,
              judul: 'Estimasi total kerugian',
              nilai: _formatRupiah(_totalKerugian),
              keterangan:
                  '$_catatanDenganHarga dari $_totalCatatan catatan memiliki data harga',
              warnaKartu: gelap
                  ? const Color(0xFF15383E)
                  : const Color(0xFFE4F3F4),
              warnaAksen: gelap
                  ? const Color(0xFF72C9D2)
                  : const Color(0xFF36AFC0),
            ),
          ],
        );
      },
    );
  }

  Widget _kartuRingkasan({
    required IconData ikon,
    required String judul,
    required String nilai,
    required String keterangan,
    required Color warnaKartu,
    required Color warnaAksen,
  }) {
    final tema = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      color: warnaKartu,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: warnaAksen.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(ikon, color: warnaAksen, size: 20),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    judul,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.labelLarge?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                nilai,
                style: tema.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Align(
                alignment: Alignment.topLeft,
                child: Text(
                  keterangan,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _judulBagian(String judul, String subtitle) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          judul,
          style: tema.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: tema.textTheme.bodyMedium?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _bagianTren(List<_TitikTren> tren) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _judulBagian(
              'Tren Pemborosan',
              'Perkembangan jumlah catatan makanan terbuang.',
            ),
            const SizedBox(height: 16),
            if (tren.isEmpty)
              _keadaanKosong(
                ikon: Icons.show_chart_rounded,
                pesan:
                    'Belum ada tren yang dapat ditampilkan pada periode ini.',
              )
            else
              SizedBox(height: 220, child: _diagramTren(tren)),
          ],
        ),
      ),
    );
  }

  Widget _diagramTren(List<_TitikTren> tren) {
    final tema = Theme.of(context);
    final warnaGaris = tema.colorScheme.primary;
    final warnaMint = tema.brightness == Brightness.dark
        ? const Color(0xFF81CFA8)
        : const Color(0xFF36A878);
    final warnaTeal = tema.brightness == Brightness.dark
        ? const Color(0xFF72C9D2)
        : const Color(0xFF36AFC0);
    final warnaTitik = tema.colorScheme.surface;
    final jumlahMaksimum = tren.fold<int>(
      0,
      (nilai, titik) => math.max(nilai, titik.jumlah),
    );
    final intervalY = jumlahMaksimum <= 4 ? 1 : (jumlahMaksimum / 4).ceil();
    final batasY = math
        .max(intervalY, ((jumlahMaksimum / intervalY).ceil()) * intervalY)
        .toDouble();
    final intervalLabel = switch (_periode) {
      _PeriodeStatistik.tujuhHari => 1,
      _PeriodeStatistik.tigaPuluhHari => 6,
      _PeriodeStatistik.semuaWaktu => math.max(
        1,
        ((tren.length - 1) / 5).ceil(),
      ),
    };
    final batasX = math.max(1, tren.length - 1).toDouble();

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: batasX,
        minY: 0,
        maxY: batasY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: intervalY.toDouble(),
          getDrawingHorizontalLine: (_) => FlLine(
            color: tema.colorScheme.outlineVariant.withValues(alpha: 0.24),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: intervalY.toDouble(),
              getTitlesWidget: (nilai, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  nilai.round().toString(),
                  style: tema.textTheme.labelSmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: intervalLabel.toDouble(),
              getTitlesWidget: (nilai, meta) {
                final index = nilai.round();
                if ((nilai - index).abs() > 0.15 ||
                    index < 0 ||
                    index >= tren.length) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    _labelTanggalTren(tren[index]),
                    maxLines: 1,
                    style: tema.textTheme.labelSmall?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchSpotThreshold: 16,
          getTouchedSpotIndicator: (barData, spotIndexes) => spotIndexes
              .map(
                (_) => TouchedSpotIndicatorData(
                  FlLine(
                    color: warnaTeal.withValues(alpha: 0.55),
                    strokeWidth: 1.2,
                  ),
                  FlDotData(
                    getDotPainter: (spot, percent, bar, index) =>
                        FlDotCirclePainter(
                          radius: 6,
                          color: warnaTeal,
                          strokeWidth: 3,
                          strokeColor: warnaTitik,
                        ),
                  ),
                ),
              )
              .toList(),
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => tema.colorScheme.inverseSurface,
            tooltipBorderRadius: BorderRadius.circular(10),
            tooltipPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            tooltipMargin: 12,
            maxContentWidth: 140,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItems: (sentuhan) => sentuhan.map((spot) {
              final index = spot.x.round().clamp(0, tren.length - 1);
              final titik = tren[index];
              return LineTooltipItem(
                '${_labelTanggalTren(titik)}\n${titik.jumlah} catatan',
                TextStyle(
                  color: tema.colorScheme.onInverseSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var index = 0; index < tren.length; index++)
                FlSpot(index.toDouble(), tren[index].jumlah.toDouble()),
            ],
            isCurved: true,
            curveSmoothness: 0.26,
            preventCurveOverShooting: true,
            gradient: LinearGradient(
              colors: [warnaGaris, warnaMint, warnaTeal],
            ),
            barWidth: 2.8,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) =>
                  FlDotCirclePainter(
                    radius: 4,
                    color: warnaGaris,
                    strokeWidth: 2,
                    strokeColor: warnaTitik,
                  ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  warnaMint.withValues(alpha: 0.22),
                  warnaTeal.withValues(alpha: 0.10),
                  warnaMint.withValues(alpha: 0.01),
                ],
                stops: const [0, 0.42, 1],
              ),
            ),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  Widget _bagianAlasan(Map<String, int> jumlah, Map<String, int> persentase) {
    final warna = _warnaAlasan(Theme.of(context).brightness == Brightness.dark);
    final sections = <PieChartSectionData>[];

    for (var index = 0; index < _kategoriAlasan.length; index++) {
      final kategori = _kategoriAlasan[index];
      final nilai = jumlah[kategori.nama] ?? 0;
      if (nilai == 0) continue;
      sections.add(
        PieChartSectionData(
          value: nilai.toDouble(),
          color: warna[index],
          radius: 30,
          showTitle: false,
        ),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _judulBagian(
              'Alasan Pemborosan',
              'Proporsi berdasarkan jumlah catatan.',
            ),
            const SizedBox(height: 12),
            if (_totalCatatan == 0)
              _keadaanKosong(
                ikon: Icons.donut_large_rounded,
                pesan: 'Belum ada data alasan pada periode ini.',
              )
            else ...[
              SizedBox(
                height: 200,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sections: sections,
                        centerSpaceRadius: 48,
                        sectionsSpace: 3,
                        startDegreeOffset: -90,
                      ),
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeInOut,
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$_totalCatatan',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'catatan',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              for (var index = 0; index < _kategoriAlasan.length; index++)
                _barisLegenda(
                  kategori: _kategoriAlasan[index].nama,
                  jumlah: jumlah[_kategoriAlasan[index].nama] ?? 0,
                  persentase: persentase[_kategoriAlasan[index].nama] ?? 0,
                  warna: warna[index],
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _barisLegenda({
    required String kategori,
    required int jumlah,
    required int persentase,
    required Color warna,
  }) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: warna, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              kategori,
              style: tema.textTheme.bodyMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$jumlah catatan · $persentase%',
            style: tema.textTheme.bodySmall?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bagianInsight(Map<String, int> jumlah, Map<String, int> persentase) {
    final tema = Theme.of(context);
    if (_totalCatatan == 0) {
      return _kartuInsight(
        ikon: Icons.lightbulb_outline_rounded,
        judul: 'Insight Pemborosan',
        pesan:
            'Insight belum tersedia karena belum ada catatan pada periode ini.',
      );
    }

    var kategoriTeratas = _kategoriAlasan.first;
    for (final kategori in _kategoriAlasan.skip(1)) {
      if ((jumlah[kategori.nama] ?? 0) > (jumlah[kategoriTeratas.nama] ?? 0)) {
        kategoriTeratas = kategori;
      }
    }

    final jumlahTeratas = jumlah[kategoriTeratas.nama] ?? 0;
    final nilaiPersen = persentase[kategoriTeratas.nama] ?? 0;
    final saran = switch (kategoriTeratas.nama) {
      'Basi atau rusak' => 'Perhatikan cara penyimpanan dan gunakan makanan sebelum kualitasnya menurun.',
      'Kedaluwarsa' => 'Periksa tanggal pada stok secara berkala dan dahulukan makanan yang lebih dekat kedaluwarsa.',
      'Berbau atau berubah warna' => 'Periksa kondisi makanan secara berkala dan simpan sesuai kebutuhan bahan.',
      _ => 'Catat alasan pemborosan secara konsisten agar kamu dapat mengenali kebiasaan yang bisa diperbaiki.',
    };

    return _kartuInsight(
      ikon: Icons.lightbulb_outline_rounded,
      judul: 'Insight Pemborosan',
      pesan:
          'Alasan yang paling sering tercatat adalah ${kategoriTeratas.nama} '
          '($jumlahTeratas dari $_totalCatatan catatan, $nilaiPersen%). $saran',
      warnaLatar: tema.colorScheme.secondaryContainer,
    );
  }

  Widget _kartuInsight({
    required IconData ikon,
    required String judul,
    required String pesan,
    Color? warnaLatar,
  }) {
    final tema = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: warnaLatar ?? tema.colorScheme.surfaceContainerLow,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(ikon, color: tema.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(judul, style: tema.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(pesan),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _keteranganData() {
    final tema = Theme.of(context);
    return Text(
      'Statistik dihitung dari catatan sampah makanan yang tersimpan di '
      'perangkat ini. Estimasi kerugian hanya menghitung catatan dengan data harga.',
      style: tema.textTheme.bodySmall?.copyWith(
        color: tema.colorScheme.onSurfaceVariant,
      ),
    );
  }

  Widget _keadaanKosong({required IconData ikon, required String pesan}) {
    final tema = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      ),
      child: Column(
        children: [
          Icon(ikon, size: 36, color: tema.colorScheme.primary),
          const SizedBox(height: 8),
          Text(pesan, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
