import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../services/expiry_notification_service.dart';

class ArchivedBatchesScreen extends StatefulWidget {
  const ArchivedBatchesScreen({super.key});

  @override
  State<ArchivedBatchesScreen> createState() => _ArchivedBatchesScreenState();
}

class _ArchivedBatchesScreenState extends State<ArchivedBatchesScreen> {
  List<Map<String, dynamic>> _batches = [];
  bool _memuat = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muatBatch();
  }

  Future<void> _muatBatch() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final hasil = await db.rawQuery('''
        SELECT
          b.*,
          f.name AS food_name,
          c.name AS category_name
        FROM food_batches b
        INNER JOIN food_items f ON f.id = b.food_item_id
        LEFT JOIN food_categories c ON c.id = f.category_id
        WHERE b.is_archived = 1
          AND f.is_archived = 0
        ORDER BY b.updated_at DESC, f.name COLLATE NOCASE ASC
      ''');

      if (!mounted) return;

      setState(() {
        _batches = hasil;
        _memuat = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _memuat = false;
      });
    }
  }

  String _formatJumlah(dynamic jumlah) {
    final nilai = (jumlah as num).toDouble();

    return nilai == nilai.truncateToDouble()
        ? nilai.toInt().toString()
        : nilai.toString();
  }

  String _formatTanggal(dynamic tanggal) {
    if (tanggal == null || tanggal.toString().isEmpty) {
      return 'Belum ditentukan';
    }

    final bagian = tanggal.toString().split('-');
    if (bagian.length != 3) return tanggal.toString();

    return '${bagian[2]}/${bagian[1]}/${bagian[0]}';
  }

  String _statusKedaluwarsa(dynamic tanggal) {
    if (tanggal == null || tanggal.toString().trim().isEmpty) {
      return 'Tanggal tidak diketahui';
    }

    final kedaluwarsa = DateTime.tryParse(
      tanggal.toString().trim().split('T').first,
    );

    if (kedaluwarsa == null) return 'Tanggal tidak valid';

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
    if (status == 'Kedaluwarsa' || status == 'Tanggal tidak valid') {
      return warna.error;
    }

    if (status == 'Kedaluwarsa hari ini' ||
        status == 'Segera kedaluwarsa' ||
        status == 'Tanggal tidak diketahui') {
      return warna.tertiary;
    }

    return warna.primary;
  }

  Future<void> _pulihkanBatch(Map<String, dynamic> batch) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pulihkan Batch?'),
        content: Text(
          'Batch ${batch['food_name']} sebanyak '
          '${_formatJumlah(batch['quantity'])} ${batch['unit']} '
          'akan dikembalikan ke stok aktif.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Pulihkan'),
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
          {'is_archived': 0, 'updated_at': DateTime.now().toIso8601String()},
          where: 'id = ? AND is_archived = 1',
          whereArgs: [batch['id']],
        );

        if (jumlah > 0) {
          final hasil = await txn.query(
            'food_batches',
            columns: ['sync_id'],
            where: 'id = ?',
            whereArgs: [batch['id']],
            limit: 1,
          );

          if (hasil.isEmpty || hasil.first['sync_id'] == null) {
            throw StateError('Sync ID batch tidak ditemukan.');
          }

          await txn.insert('sync_queue', {
            'entity_type': 'food_batches',
            'sync_id': hasil.first['sync_id'].toString(),
            'operation': 'upsert',
            'created_at': DateTime.now().toIso8601String(),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });

      await ExpiryNotificationService.instance.reconcileSchedules();
      await _muatBatch();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Batch berhasil dipulihkan.')),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal memulihkan batch: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Arsip Batch')),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'Gagal memuat arsip batch.',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () {
                        setState(() => _memuat = true);
                        _muatBatch();
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : _batches.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 64,
                      color: warna.primary,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Belum ada batch yang diarsipkan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Batch yang kamu arsipkan akan muncul di sini.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _muatBatch,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _batches.length,
                itemBuilder: (context, index) {
                  final batch = _batches[index];
                  final status = _statusKedaluwarsa(batch['expiry_date']);
                  final warnaStatus = _warnaStatus(status, warna);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                color: warna.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      batch['food_name']?.toString() ??
                                          'Makanan',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    if (batch['category_name'] != null)
                                      Text(
                                        batch['category_name'].toString(),
                                        style: TextStyle(
                                          color: warna.onSurfaceVariant,
                                          fontSize: 12,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Jumlah: ${_formatJumlah(batch['quantity'])} '
                            '${batch['unit']}',
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tanggal pembelian: '
                            '${_formatTanggal(batch['purchase_date'])}',
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Kedaluwarsa: '
                            '${_formatTanggal(batch['expiry_date'])}',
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
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => _pulihkanBatch(batch),
                              icon: const Icon(Icons.unarchive_outlined),
                              label: const Text('Pulihkan Batch'),
                            ),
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
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
