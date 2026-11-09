
import 'package:flutter/material.dart';

import '../database/database_helper.dart';

class FoodDetailScreen extends StatefulWidget {
  final int foodId;
  final String foodName;
  final String categoryName;

  const FoodDetailScreen({
    super.key,
    required this.foodId,
    required this.foodName,
    required this.categoryName,
  });

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  List<Map<String, dynamic>> _batches = [];
  bool _memuat = true;
  String? _error;

  static const List<String> _satuan = [
    'pcs',
    'butir',
    'bungkus',
    'botol',
    'kaleng',
    'kg',
    'g',
    'liter',
    'ml',
  ];

  @override
  void initState() {
    super.initState();
    _muatBatch();
  }

  Future<void> _muatBatch() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final hasil = await db.query(
        'food_batches',
        where: 'food_item_id = ? AND is_archived = 0',
        whereArgs: [widget.foodId],
        orderBy: '''
          CASE
            WHEN expiry_date IS NULL OR expiry_date = '' THEN 1
            ELSE 0
          END,
          expiry_date ASC
        ''',
      );

      if (!mounted) return;

      setState(() {
        _batches = hasil;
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

  String _formatTanggal(String? tanggal) {
    if (tanggal == null || tanggal.isEmpty) {
      return 'Belum ditentukan';
    }

    final bagian = tanggal.split('-');
    if (bagian.length != 3) return tanggal;

    return '${bagian[2]}/${bagian[1]}/${bagian[0]}';
  }

  String _formatJumlah(dynamic jumlah) {
    final nilai = (jumlah as num).toDouble();

    return nilai == nilai.truncateToDouble()
        ? nilai.toInt().toString()
        : nilai.toString();
  }
    
  String _statusKedaluwarsa(String? tanggal) {
    if (tanggal == null || tanggal.trim().isEmpty) {
      return 'Tanggal tidak diketahui';
    }

    final kedaluwarsa = DateTime.tryParse(tanggal.trim().split('T').first);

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

  Future<void> _tambahBatch() async {
    final hasil = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _BatchFormDialog(satuan: _satuan),
    );

    if (hasil == null) return;

    try {
      final db = await DatabaseHelper.instance.database;
      final sekarang = DateTime.now().toIso8601String();

      await db.insert('food_batches', {
        'food_item_id': widget.foodId,
        'quantity': hasil['quantity'],
        'unit': hasil['unit'],
        'purchase_date': hasil['purchase_date'],
        'expiry_date': hasil['expiry_date'],
        'price_per_unit': hasil['price_per_unit'],
        'notes': hasil['notes'],
        'created_at': sekarang,
        'updated_at': sekarang,
        'is_archived': 0,
      });

      await _muatBatch();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Batch stok berhasil ditambahkan.')),
        );
      }
    } catch (e) {
      _pesanError('Gagal menambahkan batch: $e');
    }
  }

  
  Future<void> _ubahJumlah(Map<String, dynamic> batch) async {
    final jumlahBaru = await showDialog<double>(
      context: context,
      builder: (_) => _JumlahStokDialog(
        jumlahAwal: _formatJumlah(batch['quantity']),
        satuan: batch['unit']?.toString() ?? 'pcs',
        judul: 'Ubah Jumlah Stok',
        teksTombol: 'Simpan',
        izinkanNol: true,
      ),
    );

    if (jumlahBaru == null || !mounted) return;

    try {
      final db = await DatabaseHelper.instance.database;

      await db.update(
        'food_batches',
        {
          'quantity': jumlahBaru,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ? AND food_item_id = ? AND is_archived = 0',
        whereArgs: [batch['id'], widget.foodId],
      );

      await _muatBatch();
    } catch (e) {
      _pesanError('Gagal mengubah jumlah: $e');
    }
  }

  Future<void> _gunakanBatch(Map<String, dynamic> batch) async {
    final stokSaatIni = (batch['quantity'] as num).toDouble();

    if (stokSaatIni <= 0) {
      _pesanError('Stok batch ini sudah habis.');
      return;
    }

    final jumlahDigunakan = await showDialog<double>(
      context: context,
      builder: (_) => _JumlahStokDialog(
        jumlahAwal: '',
        satuan: batch['unit']?.toString() ?? 'pcs',
        judul: 'Gunakan Makanan',
        teksTombol: 'Gunakan',
        izinkanNol: false,
        stokMaksimum: stokSaatIni,
      ),
    );

    if (jumlahDigunakan == null || !mounted) return;

    try {
      final db = await DatabaseHelper.instance.database;

      final jumlahBerubah = await db.rawUpdate(
        '''
        UPDATE food_batches
        SET quantity = quantity - ?,
            updated_at = ?
        WHERE id = ?
          AND food_item_id = ?
          AND is_archived = 0
          AND quantity >= ?
        ''',
        [
          jumlahDigunakan,
          DateTime.now().toIso8601String(),
          batch['id'],
          widget.foodId,
          jumlahDigunakan,
        ],
      );

      if (!mounted) return;

      if (jumlahBerubah == 0) {
        await _muatBatch();
        if (!mounted) return;

        _pesanError('Stok tidak mencukupi atau batch sudah tidak aktif.');
        return;
      }

      await _muatBatch();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_formatJumlah(jumlahDigunakan)} ${batch['unit']} '
            'berhasil digunakan.',
          ),
        ),
      );
    } catch (e) {
      _pesanError('Gagal menggunakan stok: $e');
    }
  }
  
  Future<void> _catatSampah(Map<String, dynamic> batch) async {
    final jumlahStok = (batch['quantity'] as num).toDouble();

    if (jumlahStok <= 0) {
      _pesanError('Stok batch ini sudah habis.');
      return;
    }

    final hasil = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _CatatSampahDialog(
        stokMaksimum: jumlahStok,
        satuan: batch['unit']?.toString() ?? 'pcs',
      ),
    );

    if (hasil == null || !mounted) return;

    try {
      await DatabaseHelper.instance.catatSampahMakanan(
        foodItemId: widget.foodId,
        foodBatchId: batch['id'] as int,
        namaMakanan: widget.foodName,
        jumlah: hasil['quantity'] as double,
        satuan: batch['unit']?.toString() ?? 'pcs',
        alasan: hasil['reason'] as String,
        hargaPerSatuan: batch['price_per_unit'] == null
            ? null
            : (batch['price_per_unit'] as num).toDouble(),
        catatan: hasil['notes'] as String?,
      );

      await _muatBatch();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sampah makanan berhasil dicatat dan stok diperbarui.'),
        ),
      );
    } catch (e) {
      _pesanError('Gagal mencatat sampah makanan: $e');
    }
  }
  Future<void> _arsipkanBatch(Map<String, dynamic> batch) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Arsipkan Batch?'),
        content: const Text(
          'Batch ini akan disembunyikan dari stok aktif. '
          'Data batch tetap tersimpan di database.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Arsipkan'),
          ),
        ],
      ),
    );

    if (setuju != true) return;

    try {
      final db = await DatabaseHelper.instance.database;

      await db.update(
        'food_batches',
        {
          'is_archived': 1,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ? AND food_item_id = ?',
        whereArgs: [batch['id'], widget.foodId],
      );

      await _muatBatch();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Batch berhasil diarsipkan.')),
        );
      }
    } catch (e) {
      _pesanError('Gagal mengarsipkan batch: $e');
    }
  }

  void _pesanError(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Detail Makanan',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _tambahBatch,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Batch'),
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Gagal memuat detail makanan.'),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () {
                          setState(() => _memuat = true);
                          _muatBatch();
                        },
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _muatBatch,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Row(
                            children: [
                              Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: warna.primaryContainer,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Icon(
                                  Icons.restaurant_rounded,
                                  size: 30,
                                  color: warna.primary,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.foodName,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(widget.categoryName),
                                    const SizedBox(height: 4),
                                    Text('${_batches.length} batch aktif'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Daftar Batch',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_batches.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.inventory_2_outlined,
                                  size: 48,
                                  color: warna.primary,
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Belum ada stok aktif',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Tekan Tambah Batch untuk mencatat stok.',
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ..._batches.map((batch) {
                          final jumlah =
                              _formatJumlah(batch['quantity']);
                          final satuan = batch['unit']?.toString() ?? 'pcs';
                          final kedaluwarsa =
                              batch['expiry_date']?.toString();
                          final status = _statusKedaluwarsa(kedaluwarsa);
                          final warnaStatus = _warnaStatus(status, warna);

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => _ubahJumlah(batch),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 6,
                                            horizontal: 4,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  '$jumlah $satuan',
                                                  style: const TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Icon(
                                                Icons.edit_outlined,
                                                size: 16,
                                                color: warna.primary,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                      PopupMenuButton<String>(
                                        tooltip: 'Kelola batch',
                                        onSelected: (aksi) {
                                          if (aksi == 'ubah') {
                                            _ubahJumlah(batch);
                                          } else if (aksi == 'arsip') {
                                            _arsipkanBatch(batch);
                                          }
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem(
                                            value: 'ubah',
                                            child: Row(
                                              children: [
                                                Icon(Icons.edit_outlined),
                                                SizedBox(width: 10),
                                                Text('Ubah jumlah'),
                                              ],
                                            ),
                                          ),
                                          PopupMenuItem(
                                            value: 'arsip',
                                            child: Row(
                                              children: [
                                                Icon(Icons.archive_outlined),
                                                SizedBox(width: 10),
                                                Text('Arsipkan batch'),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Tanggal pembelian: '
                                    '${_formatTanggal(batch['purchase_date']?.toString())}',
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Kedaluwarsa: '
                                    '${_formatTanggal(kedaluwarsa)}',
                                  ),
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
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
                                  ),                                 
                                    const SizedBox(height: 12),
                                    
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: (batch['quantity'] as num) > 0
                                              ? () => _gunakanBatch(batch)
                                              : null,
                                          icon: const Icon(Icons.restaurant_rounded),
                                          label: const Text('Gunakan Makanan'),
                                        ),
                                        const SizedBox(height: 8),
                                        OutlinedButton.icon(
                                          onPressed: (batch['quantity'] as num) > 0
                                              ? () => _catatSampah(batch)
                                              : null,
                                          icon: const Icon(Icons.delete_outline_rounded),
                                          label: const Text('Catat Sampah'),
                                        ),
                                      ],
                                    ),
                                  if (batch['price_per_unit'] != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Harga per satuan: '
                                      '${batch['price_per_unit']}',
                                    ),
                                  ],
                                  if ((batch['notes'] ?? '')
                                      .toString()
                                      .trim()
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text('Catatan: ${batch['notes']}'),
                                  ],
                                  if ((batch['quantity'] as num) == 0) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Stok habis',
                                      style: TextStyle(
                                        color: warna.error,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }
}

class _BatchFormDialog extends StatefulWidget {
  final List<String> satuan;

  const _BatchFormDialog({required this.satuan});

  @override
  State<_BatchFormDialog> createState() => _BatchFormDialogState();
}

class _CatatSampahDialog extends StatefulWidget {
  final double stokMaksimum;
  final String satuan;

  const _CatatSampahDialog({
    required this.stokMaksimum,
    required this.satuan,
  });

  @override
  State<_CatatSampahDialog> createState() => _CatatSampahDialogState();
}

class _CatatSampahDialogState extends State<_CatatSampahDialog> {
  final _formKey = GlobalKey<FormState>();
  final _jumlah = TextEditingController();
  final _catatan = TextEditingController();

  String _alasan = 'Kedaluwarsa';

  static const List<String> _daftarAlasan = [
    'Kedaluwarsa',
    'Basi atau rusak',
    'Sisa makanan',
    'Berbau atau berubah warna',
    'Lainnya',
  ];

  @override
  void dispose() {
    _jumlah.dispose();
    _catatan.dispose();
    super.dispose();
  }

  String _formatJumlah(double nilai) {
    return nilai == nilai.truncateToDouble()
        ? nilai.toInt().toString()
        : nilai.toString();
  }

  void _simpan() {
    if (!_formKey.currentState!.validate()) return;

    final jumlah = double.parse(
      _jumlah.text.trim().replaceAll(',', '.'),
    );

    Navigator.pop(context, {
      'quantity': jumlah,
      'reason': _alasan,
      'notes': _catatan.text.trim().isEmpty
          ? null
          : _catatan.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Catat Sampah Makanan'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Stok tersedia: '
                  '${_formatJumlah(widget.stokMaksimum)} '
                  '${widget.satuan}',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _jumlah,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Jumlah yang dibuang',
                    suffixText: widget.satuan,
                    hintText: 'Contoh: 1',
                  ),
                  validator: (teks) {
                    final nilai = double.tryParse(
                      (teks ?? '').trim().replaceAll(',', '.'),
                    );

                    if (nilai == null ||
                        !nilai.isFinite ||
                        nilai <= 0) {
                      return 'Masukkan jumlah yang valid.';
                    }

                    if (nilai > widget.stokMaksimum) {
                      return 'Jumlah melebihi stok tersedia.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _alasan,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Alasan pembuangan',
                  ),
                  items: _daftarAlasan.map((alasan) {
                    return DropdownMenuItem(
                      value: alasan,
                      child: Text(alasan),
                    );
                  }).toList(),
                  onChanged: (nilai) {
                    if (nilai != null) {
                      setState(() => _alasan = nilai);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _catatan,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                    hintText: 'Contoh: sayur sudah layu',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: _simpan,
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('Catat Sampah'),
        ),
      ],
    );
  }
}
class _JumlahStokDialog extends StatefulWidget {
  final String jumlahAwal;
  final String satuan;
  final String judul;
  final String teksTombol;  
  final bool izinkanNol;
  final double? stokMaksimum;

  const _JumlahStokDialog({
    required this.jumlahAwal,
    required this.satuan,
    required this.judul,
    required this.teksTombol,
    required this.izinkanNol,
    this.stokMaksimum,
  });

  @override
  State<_JumlahStokDialog> createState() => _JumlahStokDialogState();
}

class _JumlahStokDialogState extends State<_JumlahStokDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.jumlahAwal);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _tampilkanPesan(String pesan) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(pesan)),
    );
  }

  String _formatJumlah(double nilai) {
    return nilai == nilai.truncateToDouble()
        ? nilai.toInt().toString()
        : nilai.toString();
  }

  void _konfirmasi() {
    final teks = _controller.text.trim().replaceAll(',', '.');
    final nilai = double.tryParse(teks);

    if (nilai == null || !nilai.isFinite) {
      _tampilkanPesan('Masukkan jumlah yang valid.');
      return;
    }

    if (widget.izinkanNol ? nilai < 0 : nilai <= 0) {
      _tampilkanPesan(
        widget.izinkanNol
            ? 'Jumlah tidak boleh negatif.'
            : 'Jumlah penggunaan harus lebih besar dari nol.',
      );
      return;
    }

    final maksimum = widget.stokMaksimum;
    if (maksimum != null && nilai > maksimum) {
      _tampilkanPesan('Jumlah penggunaan melebihi stok tersedia.');
      return;
    }

    Navigator.pop(context, nilai);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.judul),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.stokMaksimum != null) ...[
            Text(
              'Stok tersedia: '
              '${_formatJumlah(widget.stokMaksimum!)} ${widget.satuan}',
            ),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            decoration: InputDecoration(
              labelText: widget.stokMaksimum != null
                  ? 'Jumlah yang digunakan'
                  : 'Jumlah',
              suffixText: widget.satuan,
              hintText: 'Contoh: 2',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _konfirmasi,
          child: Text(widget.teksTombol),
        ),
      ],
    );
  }
}
class _BatchFormDialogState extends State<_BatchFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _jumlah = TextEditingController(text: '1');
  final _harga = TextEditingController();
  final _catatan = TextEditingController();

  late String _unit;
  DateTime _pembelian = DateTime.now();
  DateTime? _kedaluwarsa;

  @override
  void initState() {
    super.initState();
    _unit = widget.satuan.first;
  }

  @override
  void dispose() {
    _jumlah.dispose();
    _harga.dispose();
    _catatan.dispose();
    super.dispose();
  }

  String _tanggal(DateTime tanggal) {
    final bulan = tanggal.month.toString().padLeft(2, '0');
    final hari = tanggal.day.toString().padLeft(2, '0');

    return '${tanggal.year}-$bulan-$hari';
  }

  Future<DateTime?> _pilihTanggal(DateTime awal) {
    return showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
  }

  void _simpan() {
    if (!_formKey.currentState!.validate()) return;

    final jumlah =
        double.parse(_jumlah.text.trim().replaceAll(',', '.'));

    final hargaTeks = _harga.text.trim().replaceAll(',', '.');
    final harga = hargaTeks.isEmpty ? null : double.tryParse(hargaTeks);

    if (hargaTeks.isNotEmpty &&
        (harga == null || !harga.isFinite || harga < 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harga harus berupa angka nonnegatif.')),
      );
      return;
    }

    if (_kedaluwarsa != null &&
        _kedaluwarsa!.isBefore(
          DateTime(_pembelian.year, _pembelian.month, _pembelian.day),
        )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tanggal kedaluwarsa tidak boleh sebelum pembelian.'),
        ),
      );
      return;
    }

    Navigator.pop(context, {
      'quantity': jumlah,
      'unit': _unit,
      'purchase_date': _tanggal(_pembelian),
      'expiry_date':
          _kedaluwarsa == null ? null : _tanggal(_kedaluwarsa!),
      'price_per_unit': harga,
      'notes': _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah Batch Stok'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _jumlah,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Jumlah stok'),
                  validator: (teks) {
                    final nilai = double.tryParse(
                      (teks ?? '').trim().replaceAll(',', '.'),
                    );

                    if (nilai == null ||
                        !nilai.isFinite ||
                        nilai < 0) {
                      return 'Masukkan jumlah yang valid.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _unit,
                  decoration: const InputDecoration(labelText: 'Satuan'),
                  items: widget.satuan
                      .map(
                        (unit) => DropdownMenuItem(
                          value: unit,
                          child: Text(unit),
                        ),
                      )
                      .toList(),
                  onChanged: (nilai) {
                    if (nilai != null) setState(() => _unit = nilai);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _harga,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Harga per satuan (opsional)',
                    prefixText: 'Rp ',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _catatan,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Catatan batch (opsional)',
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tanggal pembelian'),
                  subtitle: Text(_tanggal(_pembelian)),
                  trailing: const Icon(Icons.calendar_month_rounded),
                  onTap: () async {
                    final hasil = await _pilihTanggal(_pembelian);
                    if (hasil != null) {
                      setState(() => _pembelian = hasil);
                    }
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tanggal kedaluwarsa'),
                  subtitle: Text(
                    _kedaluwarsa == null
                        ? 'Belum ditentukan'
                        : _tanggal(_kedaluwarsa!),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_kedaluwarsa != null)
                        IconButton(
                          tooltip: 'Hapus tanggal',
                          onPressed: () {
                            setState(() => _kedaluwarsa = null);
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                      const Icon(Icons.event_outlined),
                    ],
                  ),
                  onTap: () async {
                    final hasil = await _pilihTanggal(
                      _kedaluwarsa ?? _pembelian,
                    );

                    if (hasil != null) {
                      setState(() => _kedaluwarsa = hasil);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _simpan,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
