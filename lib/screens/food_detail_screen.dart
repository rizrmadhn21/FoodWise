import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../services/expiry_notification_service.dart';
import '../theme/app_theme.dart';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

String _formatJumlahTampilan(double nilai) {
  final teks = nilai.toStringAsFixed(9);
  final tanpaNolAkhir = teks.replaceFirst(RegExp(r'\.?0+$'), '');
  return tanpaNolAkhir.replaceAll('.', ',');
}

double _faktorKonversiSatuan(String satuan) {
  return satuan.toLowerCase() == 'kg' || satuan.toLowerCase() == 'liter'
      ? 1000
      : 1;
}

String _satuanInputSesuai(String satuan) {
  return switch (satuan.toLowerCase()) {
    'kg' => 'g',
    'liter' => 'ml',
    _ => satuan,
  };
}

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
  String? _catatanMakanan;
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
      final makanan = await db.query(
        'food_items',
        columns: ['notes'],
        where: 'id = ?',
        whereArgs: [widget.foodId],
        limit: 1,
      );

      if (!mounted) return;

      setState(() {
        _batches = hasil;
        _catatanMakanan = makanan.isEmpty
            ? null
            : makanan.first['notes']?.toString();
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
    return _formatJumlahTampilan(nilai);
  }

  String _ringkasanJumlahStok() {
    final jumlahPerSatuan = <String, double>{};
    for (final batch in _batches) {
      final satuan = batch['unit']?.toString() ?? 'pcs';
      jumlahPerSatuan.update(
        satuan,
        (jumlah) => jumlah + (batch['quantity'] as num).toDouble(),
        ifAbsent: () => (batch['quantity'] as num).toDouble(),
      );
    }

    if (jumlahPerSatuan.isEmpty) return '0';
    return jumlahPerSatuan.entries
        .map((entry) => '${_formatJumlah(entry.value)} ${entry.key}')
        .join(' · ');
  }

  String _labelStatus(String? tanggal) {
    final status = _statusKedaluwarsa(tanggal);
    if (status == 'Belum mendekati kedaluwarsa') return 'Baik';
    if (status == 'Kedaluwarsa hari ini') return 'Hari ini';
    if (status == 'Segera kedaluwarsa') {
      final date = DateTime.tryParse(tanggal!.trim().split('T').first);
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

    if (status == 'Kedaluwarsa hari ini' || status == 'Segera kedaluwarsa') {
      return warna.primary;
    }

    if (status == 'Belum mendekati kedaluwarsa') {
      return warna.primary;
    }

    return warna.onSurfaceVariant;
  }

  Future<void> _catatAntreanBatch(DatabaseExecutor db, int batchId) async {
    final hasil = await db.query(
      'food_batches',
      columns: ['sync_id'],
      where: 'id = ?',
      whereArgs: [batchId],
      limit: 1,
    );

    if (hasil.isEmpty || hasil.first['sync_id'] == null) {
      throw StateError('Sync ID batch tidak ditemukan.');
    }

    final syncId = hasil.first['sync_id'].toString();

    await db.insert('sync_queue', {
      'entity_type': 'food_batches',
      'sync_id': syncId,
      'operation': 'upsert',
      'created_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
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
      final syncId = const Uuid().v4();

      await db.transaction((txn) async {
        final batchId = await txn.insert('food_batches', {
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
          'sync_id': syncId,
        });

        await _catatAntreanBatch(txn, batchId);
      });

      await ExpiryNotificationService.instance.reconcileSchedules();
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

  Future<void> _editBatch(Map<String, dynamic> batch) async {
    final hasil = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _BatchFormDialog(satuan: _satuan, batch: batch),
    );

    if (hasil == null) return;

    try {
      final db = await DatabaseHelper.instance.database;

      final jumlahBerubah = await db.transaction((txn) async {
        final jumlah = await txn.update(
          'food_batches',
          {...hasil, 'updated_at': DateTime.now().toIso8601String()},
          where: 'id = ? AND food_item_id = ? AND is_archived = 0',
          whereArgs: [batch['id'], widget.foodId],
        );

        if (jumlah > 0) {
          await _catatAntreanBatch(txn, batch['id'] as int);
        }

        return jumlah;
      });

      if (jumlahBerubah == 0) {
        _pesanError('Batch tidak ditemukan atau sudah diarsipkan.');
        return;
      }

      await ExpiryNotificationService.instance.reconcileSchedules();
      await _muatBatch();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Batch stok berhasil diperbarui.')),
        );
      }
    } catch (e) {
      _pesanError('Gagal mengedit batch: $e');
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

      await db.transaction((txn) async {
        final jumlah = await txn.update(
          'food_batches',
          {
            'quantity': jumlahBaru,
            'updated_at': DateTime.now().toIso8601String(),
          },
          where: 'id = ? AND food_item_id = ? AND is_archived = 0',
          whereArgs: [batch['id'], widget.foodId],
        );

        if (jumlah > 0) {
          await _catatAntreanBatch(txn, batch['id'] as int);
        }
      });

      await ExpiryNotificationService.instance.reconcileSchedules();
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

    final hasil = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _GunakanMakananDialog(
        satuan: batch['unit']?.toString() ?? 'pcs',
        stokMaksimum: stokSaatIni,
      ),
    );

    if (hasil == null || !mounted) return;

    try {
      final jumlahDigunakan = hasil['quantity'] as double;
      await DatabaseHelper.instance.gunakanBatch(
        foodItemId: widget.foodId,
        foodBatchId: batch['id'] as int,
        jumlah: jumlahDigunakan,
        satuan: batch['unit']?.toString() ?? 'pcs',
      );
      await ExpiryNotificationService.instance.reconcileSchedules();

      await _muatBatch();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${hasil['displayQuantity'] ?? _formatJumlah(jumlahDigunakan)} '
            '${hasil['displayUnit'] ?? batch['unit']} '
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
        hargaPerSatuan: (batch['price_per_unit'] as num?)?.toDouble(),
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
        jumlahTercatat: hasil['recordQuantity'] as double?,
        satuanTercatat: hasil['recordUnit'] as String?,
        alasan: hasil['reason'] as String,
        catatan: hasil['notes'] as String?,
      );
      await ExpiryNotificationService.instance.reconcileSchedules();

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

      await db.transaction((txn) async {
        final jumlah = await txn.update(
          'food_batches',
          {'is_archived': 1, 'updated_at': DateTime.now().toIso8601String()},
          where: 'id = ? AND food_item_id = ?',
          whereArgs: [batch['id'], widget.foodId],
        );

        if (jumlah > 0) {
          await _catatAntreanBatch(txn, batch['id'] as int);
        }
      });

      await ExpiryNotificationService.instance.reconcileSchedules();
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

  Future<void> _hapusBatch(Map<String, dynamic> batch) async {
    final jumlah = _formatJumlah(batch['quantity']);
    final satuan = batch['unit']?.toString() ?? 'pcs';
    final warnaHapus = Theme.of(context).brightness == Brightness.dark
        ? Colors.redAccent
        : Colors.red.shade700;
    final setuju = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.delete_outline_rounded, color: warnaHapus),
        title: const Text('Hapus batch?'),
        content: Text(
          'Batch dengan stok $jumlah $satuan akan dihapus permanen. '
          'Catatan sampah terkait tetap tersimpan. Tindakan ini tidak dapat '
          'dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: warnaHapus,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus permanen'),
          ),
        ],
      ),
    );

    if (setuju != true) return;

    try {
      final db = await DatabaseHelper.instance.database;
      final batchId = batch['id'] as int;

      final jumlahTerhapus = await db.transaction((txn) async {
        final existing = await txn.query(
          'food_batches',
          columns: ['sync_id', 'synced_at'],
          where: 'id = ? AND food_item_id = ? AND is_archived = 0',
          whereArgs: [batchId, widget.foodId],
          limit: 1,
        );

        if (existing.isEmpty) return 0;

        final syncId = existing.first['sync_id']?.toString();
        if (syncId == null || syncId.isEmpty) {
          throw StateError('Sync ID batch tidak ditemukan.');
        }

        final deleted = await txn.delete(
          'food_batches',
          where: 'id = ? AND food_item_id = ? AND is_archived = 0',
          whereArgs: [batchId, widget.foodId],
        );

        if (deleted == 0) return 0;

        if (existing.first['synced_at'] != null) {
          await txn.insert('sync_queue', {
            'entity_type': 'food_batches',
            'sync_id': syncId,
            'operation': 'delete',
            'created_at': DateTime.now().toIso8601String(),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        } else {
          await txn.delete(
            'sync_queue',
            where: 'entity_type = ? AND sync_id = ?',
            whereArgs: ['food_batches', syncId],
          );
        }

        return deleted;
      });

      if (jumlahTerhapus == 0) {
        _pesanError('Batch tidak ditemukan atau sudah tidak aktif.');
        return;
      }

      await ExpiryNotificationService.instance.reconcileSchedules();
      await _muatBatch();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Batch berhasil dihapus.')),
        );
      }
    } catch (e) {
      _pesanError('Gagal menghapus batch: $e');
    }
  }

  void _pesanError(String pesan) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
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
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: warna.primaryContainer,
                      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            color: warna.surface,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.restaurant_rounded,
                            size: 34,
                            color: warna.primary,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.foodName,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(widget.categoryName),
                              const SizedBox(height: 8),
                              Text(
                                _batches.isEmpty
                                    ? 'Belum ada stok'
                                    : _batches.any(
                                        (batch) =>
                                            (batch['quantity'] as num) > 0,
                                      )
                                    ? 'Tersedia'
                                    : 'Habis',
                                style: TextStyle(
                                  color: warna.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Ringkasan stok',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: _RingkasanStokDetail(
                              judul: 'Total stok',
                              nilai: _ringkasanJumlahStok(),
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 54,
                            color: warna.outlineVariant,
                          ),
                          Expanded(
                            child: _RingkasanStokDetail(
                              judul: 'Jumlah batch',
                              nilai: '${_batches.length} batch',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Batch stok',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
                              style: TextStyle(fontWeight: FontWeight.bold),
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
                      final jumlah = _formatJumlah(batch['quantity']);
                      final satuan = batch['unit']?.toString() ?? 'pcs';
                      final kedaluwarsa = batch['expiry_date']?.toString();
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
                                                  fontSize: 16,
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
                                      if (aksi == 'edit') {
                                        _editBatch(batch);
                                      } else if (aksi == 'ubah') {
                                        _ubahJumlah(batch);
                                      } else if (aksi == 'arsip') {
                                        _arsipkanBatch(batch);
                                      } else if (aksi == 'hapus') {
                                        _hapusBatch(batch);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: const Row(
                                          children: [
                                            Icon(Icons.edit_note_outlined),
                                            SizedBox(width: 10),
                                            Text('Edit batch'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'ubah',
                                        child: const Row(
                                          children: [
                                            Icon(Icons.edit_outlined),
                                            SizedBox(width: 10),
                                            Text('Ubah jumlah'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'arsip',
                                        child: const Row(
                                          children: [
                                            Icon(Icons.archive_outlined),
                                            SizedBox(width: 10),
                                            Text('Arsipkan batch'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'hapus',
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.delete_outline_rounded,
                                              color:
                                                  Theme.of(context)
                                                          .brightness ==
                                                      Brightness.dark
                                                  ? Colors.redAccent
                                                  : Colors.red.shade700,
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              'Hapus batch',
                                              style: TextStyle(
                                                color:
                                                    Theme.of(context)
                                                            .brightness ==
                                                        Brightness.dark
                                                    ? Colors.redAccent
                                                    : Colors.red.shade700,
                                              ),
                                            ),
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
                                    _labelStatus(kedaluwarsa),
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
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                    ),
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
                  const SizedBox(height: 18),
                  const Text(
                    'Catatan',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                        _catatanMakanan?.trim().isNotEmpty == true
                            ? _catatanMakanan!
                            : 'Belum ada catatan.',
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _RingkasanStokDetail extends StatelessWidget {
  final String judul;
  final String nilai;

  const _RingkasanStokDetail({required this.judul, required this.nilai});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            judul,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            nilai,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _BatchFormDialog extends StatefulWidget {
  final List<String> satuan;
  final Map<String, dynamic>? batch;

  const _BatchFormDialog({required this.satuan, this.batch});

  @override
  State<_BatchFormDialog> createState() => _BatchFormDialogState();
}

class _GunakanMakananDialog extends StatefulWidget {
  final double stokMaksimum;
  final String satuan;

  const _GunakanMakananDialog({
    required this.stokMaksimum,
    required this.satuan,
  });

  @override
  State<_GunakanMakananDialog> createState() => _GunakanMakananDialogState();
}

class _GunakanMakananDialogState extends State<_GunakanMakananDialog> {
  final _formKey = GlobalKey<FormState>();
  final _jumlah = TextEditingController();
  final _catatan = TextEditingController();
  late String _satuanInput;

  @override
  void initState() {
    super.initState();
    _satuanInput = _satuanInputSesuai(widget.satuan);
  }

  @override
  void dispose() {
    _jumlah.dispose();
    _catatan.dispose();
    super.dispose();
  }

  String _formatJumlah(double nilai) {
    return _formatJumlahTampilan(nilai);
  }

  bool get _bisaPilihSatuan => _faktorKonversiSatuan(widget.satuan) > 1;

  double _faktorUntukSatuan(String satuan) =>
      satuan == widget.satuan ? 1 : _faktorKonversiSatuan(widget.satuan);

  double get _faktorKonversi => _faktorUntukSatuan(_satuanInput);

  double get _stokDalamSatuanInput => widget.stokMaksimum * _faktorKonversi;

  void _ubahSatuan(String? satuanBaru) {
    if (satuanBaru == null || satuanBaru == _satuanInput) return;

    final jumlahSaatIni = double.tryParse(
      _jumlah.text.trim().replaceAll(',', '.'),
    );
    final jumlahDalamStok = jumlahSaatIni == null
        ? null
        : jumlahSaatIni / _faktorKonversi;

    setState(() {
      _satuanInput = satuanBaru;
      if (jumlahDalamStok != null) {
        _jumlah.text = _formatJumlah(jumlahDalamStok * _faktorKonversi);
      }
    });
  }

  double _parseJumlah(String teks) {
    return double.parse(teks.trim().replaceAll(',', '.'));
  }

  void _konfirmasi() {
    if (!_formKey.currentState!.validate()) return;

    final jumlahInput = _parseJumlah(_jumlah.text);
    Navigator.pop(context, {
      'quantity': jumlahInput / _faktorKonversi,
      'recordQuantity': jumlahInput,
      'recordUnit': _satuanInput,
      'displayQuantity': _formatJumlah(jumlahInput),
      'displayUnit': _satuanInput,
      // Catatan hanya sementara; aplikasi belum menyimpan riwayat pemakaian.
      'notes': _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Column(
        children: [
          CircleAvatar(
            backgroundColor: warna.primaryContainer,
            foregroundColor: warna.primary,
            child: const Icon(Icons.check_rounded),
          ),
          const SizedBox(height: 12),
          const Text('Gunakan makanan', textAlign: TextAlign.center),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Stok akan dikurangi sesuai jumlah yang kamu gunakan.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Text(
                  'Stok tersedia: ${_formatJumlah(_stokDalamSatuanInput)} '
                  '$_satuanInput',
                ),
                if (_bisaPilihSatuan) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Pilih satuan jumlah yang ingin digunakan.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: warna.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _satuanInput,
                    decoration: const InputDecoration(labelText: 'Satuan'),
                    items: [_satuanInputSesuai(widget.satuan), widget.satuan]
                        .map((satuan) {
                          return DropdownMenuItem(
                            value: satuan,
                            child: Text(satuan),
                          );
                        })
                        .toList(),
                    onChanged: _ubahSatuan,
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _jumlah,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Jumlah yang digunakan',
                    suffixText: _satuanInput,
                  ),
                  validator: (teks) {
                    final jumlah = double.tryParse(
                      (teks ?? '').trim().replaceAll(',', '.'),
                    );
                    if (jumlah == null || !jumlah.isFinite || jumlah <= 0) {
                      return 'Masukkan jumlah yang valid.';
                    }
                    if (jumlah > _stokDalamSatuanInput) {
                      return 'Jumlah melebihi stok tersedia.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _catatan,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                    hintText: 'Contoh: untuk memasak makan malam',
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
        FilledButton(
          onPressed: _konfirmasi,
          child: const Text('Konfirmasi penggunaan'),
        ),
      ],
    );
  }
}

class _CatatSampahDialog extends StatefulWidget {
  final double stokMaksimum;
  final String satuan;
  final double? hargaPerSatuan;

  const _CatatSampahDialog({
    required this.stokMaksimum,
    required this.satuan,
    required this.hargaPerSatuan,
  });

  @override
  State<_CatatSampahDialog> createState() => _CatatSampahDialogState();
}

class _CatatSampahDialogState extends State<_CatatSampahDialog> {
  final _formKey = GlobalKey<FormState>();
  final _jumlah = TextEditingController();
  final _catatan = TextEditingController();
  late String _satuanInput;

  String? _alasan;

  static const List<String> _daftarAlasan = [
    'Kedaluwarsa',
    'Basi atau rusak',
    'Sisa makanan',
    'Berbau atau berubah warna',
    'Lainnya',
  ];

  @override
  void initState() {
    super.initState();
    _satuanInput = _satuanInputSesuai(widget.satuan);
  }

  @override
  void dispose() {
    _jumlah.dispose();
    _catatan.dispose();
    super.dispose();
  }

  String _formatJumlah(double nilai) {
    return _formatJumlahTampilan(nilai);
  }

  bool get _bisaPilihSatuan => _faktorKonversiSatuan(widget.satuan) > 1;

  double _faktorUntukSatuan(String satuan) =>
      satuan == widget.satuan ? 1 : _faktorKonversiSatuan(widget.satuan);

  double get _faktorKonversi => _faktorUntukSatuan(_satuanInput);

  double get _stokDalamSatuanInput => widget.stokMaksimum * _faktorKonversi;

  void _ubahSatuan(String? satuanBaru) {
    if (satuanBaru == null || satuanBaru == _satuanInput) return;

    final jumlahSaatIni = _jumlahInputSaatIni();
    final jumlahDalamStok = jumlahSaatIni == null
        ? null
        : jumlahSaatIni / _faktorKonversi;

    setState(() {
      _satuanInput = satuanBaru;
      if (jumlahDalamStok != null) {
        _jumlah.text = _formatJumlah(jumlahDalamStok * _faktorKonversi);
      }
    });
  }

  double? _jumlahInputSaatIni() {
    return double.tryParse(_jumlah.text.trim().replaceAll(',', '.'));
  }

  String _formatRupiah(double nilai) {
    final teks = nilai.round().toString();
    final hasil = StringBuffer();
    for (var index = 0; index < teks.length; index++) {
      if (index > 0 && (teks.length - index) % 3 == 0) {
        hasil.write('.');
      }
      hasil.write(teks[index]);
    }
    return 'Rp $hasil';
  }

  String _estimasi() {
    final harga = widget.hargaPerSatuan;
    final jumlah = _jumlahInputSaatIni();
    if (harga == null) return 'Tidak tersedia';
    if (jumlah == null || !jumlah.isFinite || jumlah <= 0) return '—';
    return _formatRupiah((jumlah / _faktorKonversi) * harga);
  }

  void _simpan() {
    if (!_formKey.currentState!.validate()) return;

    final jumlahInput = double.parse(_jumlah.text.trim().replaceAll(',', '.'));

    Navigator.pop(context, {
      'quantity': jumlahInput / _faktorKonversi,
      'recordQuantity': jumlahInput,
      'recordUnit': _satuanInput,
      'displayQuantity': _formatJumlah(jumlahInput),
      'displayUnit': _satuanInput,
      'reason': _alasan!,
      'notes': _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Column(
        children: [
          CircleAvatar(
            backgroundColor: warna.primaryContainer,
            foregroundColor: warna.onPrimaryContainer,
            child: const Icon(Icons.recycling_rounded),
          ),
          const SizedBox(height: 12),
          const Text('Catat sampah makanan', textAlign: TextAlign.center),
        ],
      ),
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
                  '${_formatJumlah(_stokDalamSatuanInput)} '
                  '$_satuanInput',
                ),
                if (_bisaPilihSatuan) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Pilih satuan jumlah sampah yang ingin dicatat.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: warna.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _satuanInput,
                    decoration: const InputDecoration(labelText: 'Satuan'),
                    items: [_satuanInputSesuai(widget.satuan), widget.satuan]
                        .map((satuan) {
                          return DropdownMenuItem(
                            value: satuan,
                            child: Text(satuan),
                          );
                        })
                        .toList(),
                    onChanged: _ubahSatuan,
                  ),
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: _jumlah,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Jumlah terbuang *',
                    suffixText: _satuanInput,
                    hintText: 'Contoh: 1',
                  ),
                  validator: (teks) {
                    final nilai = double.tryParse(
                      (teks ?? '').trim().replaceAll(',', '.'),
                    );

                    if (nilai == null || !nilai.isFinite || nilai <= 0) {
                      return 'Masukkan jumlah yang valid.';
                    }

                    if (nilai > _stokDalamSatuanInput) {
                      return 'Jumlah melebihi stok tersedia.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _alasan,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Alasan *'),
                  items: _daftarAlasan.map((alasan) {
                    return DropdownMenuItem(value: alasan, child: Text(alasan));
                  }).toList(),
                  onChanged: (nilai) {
                    setState(() => _alasan = nilai);
                  },
                  validator: (nilai) =>
                      nilai == null ? 'Pilih alasan pembuangan.' : null,
                ),
                const SizedBox(height: 12),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Estimasi kerugian (opsional)',
                  ),
                  child: Text(_estimasi()),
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
          label: const Text('Simpan catatan sampah'),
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

  const _JumlahStokDialog({
    required this.jumlahAwal,
    required this.satuan,
    required this.judul,
    required this.teksTombol,
    required this.izinkanNol,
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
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
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Jumlah',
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
        FilledButton(onPressed: _konfirmasi, child: Text(widget.teksTombol)),
      ],
    );
  }
}

class _BatchFormDialogState extends State<_BatchFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _jumlah = TextEditingController();
  final _harga = TextEditingController();
  final _catatan = TextEditingController();

  late String _unit;
  DateTime _pembelian = DateTime.now();
  DateTime? _kedaluwarsa;

  @override
  void initState() {
    super.initState();
    final batch = widget.batch;
    _unit = widget.satuan.contains(batch?['unit'])
        ? batch!['unit'].toString()
        : widget.satuan.first;
    if (batch == null) {
      _jumlah.text = '1';
    } else {
      _jumlah.text = (batch['quantity'] as num).toString();
      _harga.text = batch['price_per_unit']?.toString() ?? '';
      _catatan.text = batch['notes']?.toString() ?? '';
      _pembelian = _parseTanggal(batch['purchase_date']) ?? DateTime.now();
      _kedaluwarsa = _parseTanggal(batch['expiry_date']);
    }
  }

  DateTime? _parseTanggal(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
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

    final jumlah = double.parse(_jumlah.text.trim().replaceAll(',', '.'));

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
        DateTime(
          _kedaluwarsa!.year,
          _kedaluwarsa!.month,
          _kedaluwarsa!.day,
        ).isBefore(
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
      'expiry_date': _kedaluwarsa == null ? null : _tanggal(_kedaluwarsa!),
      'price_per_unit': harga,
      'notes': _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.batch == null ? 'Tambah Batch Stok' : 'Edit Batch'),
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

                    if (nilai == null || !nilai.isFinite || nilai < 0) {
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
                        (unit) =>
                            DropdownMenuItem(value: unit, child: Text(unit)),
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
          child: Text(widget.batch == null ? 'Simpan' : 'Simpan Perubahan'),
        ),
      ],
    );
  }
}
