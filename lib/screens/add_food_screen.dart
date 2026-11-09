
import 'package:flutter/material.dart';

import '../database/database_helper.dart';

class AddFoodScreen extends StatefulWidget {
  final Map<String, dynamic> kategori;

  const AddFoodScreen({
    super.key,
    required this.kategori,
  });

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _jumlahController = TextEditingController(text: '1');
  final _hargaController = TextEditingController();
  final _catatanController = TextEditingController();

  String _satuan = 'pcs';
  DateTime _tanggalPembelian = DateTime.now();
  DateTime? _tanggalKedaluwarsa;
  bool _menyimpan = false;

  final List<String> _satuanPilihan = [
    'pcs',
    'bungkus',
    'botol',
    'kaleng',
    'kg',
    'g',
    'liter',
    'ml',
  ];

  String _formatTanggal(DateTime tanggal) {
    final tahun = tanggal.year.toString().padLeft(4, '0');
    final bulan = tanggal.month.toString().padLeft(2, '0');
    final hari = tanggal.day.toString().padLeft(2, '0');

    return '$tahun-$bulan-$hari';
  }

  Future<void> _pilihTanggal({
    required bool tanggalKedaluwarsa,
  }) async {
    final awal = tanggalKedaluwarsa
        ? (_tanggalKedaluwarsa ?? _tanggalPembelian)
        : _tanggalPembelian;

    final hasil = await showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: tanggalKedaluwarsa
          ? 'Pilih tanggal kedaluwarsa'
          : 'Pilih tanggal pembelian',
    );

    if (hasil == null || !mounted) return;

    setState(() {
      if (tanggalKedaluwarsa) {
        _tanggalKedaluwarsa = hasil;
      } else {
        _tanggalPembelian = hasil;

        if (_tanggalKedaluwarsa != null &&
            _tanggalKedaluwarsa!.isBefore(hasil)) {
          _tanggalKedaluwarsa = null;
        }
      }
    });
  }

  Future<void> _simpanMakanan() async {
    if (!_formKey.currentState!.validate()) return;

    if (_tanggalKedaluwarsa != null &&
        _tanggalKedaluwarsa!.isBefore(_tanggalPembelian)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tanggal kedaluwarsa tidak boleh sebelum pembelian.',
          ),
        ),
      );
      return;
    }

    setState(() => _menyimpan = true);

    try {
      final db = DatabaseHelper.instance;
      final nama = _namaController.text.trim();
      final jumlah = double.parse(_jumlahController.text.trim());
      final hargaText = _hargaController.text.trim();

      final harga = hargaText.isEmpty
          ? null
          : double.parse(hargaText);

      await db.database.then((database) async {
        await database.transaction((txn) async {
          final sekarang = DateTime.now().toIso8601String();

          final foodId = await txn.insert('food_items', {
            'name': nama,
            'category_id': widget.kategori['id'],
            'notes': _catatanController.text.trim().isEmpty
                ? null
                : _catatanController.text.trim(),
            'created_at': sekarang,
            'updated_at': sekarang,
          });

          await txn.insert('food_batches', {
            'food_item_id': foodId,
            'quantity': jumlah,
            'unit': _satuan,
            'purchase_date': _formatTanggal(_tanggalPembelian),
            'expiry_date': _tanggalKedaluwarsa == null
                ? null
                : _formatTanggal(_tanggalKedaluwarsa!),
            'price_per_unit': harga,
            'created_at': sekarang,
            'updated_at': sekarang,
          });
        });
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Makanan berhasil disimpan!')),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan makanan: $e')),
      );
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _jumlahController.dispose();
    _hargaController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Tambah Makanan',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Kategori: ${widget.kategori['name']}',
              style: TextStyle(
                color: warna.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _namaController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama makanan *',
                hintText: 'Contoh: Susu UHT',
                prefixIcon: Icon(Icons.restaurant_rounded),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama makanan wajib diisi.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _jumlahController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Jumlah stok *',
                    ),
                    validator: (value) {
                      final jumlah = double.tryParse(value?.trim() ?? '');

                      if (jumlah == null || jumlah <= 0) {
                        return 'Masukkan jumlah di atas 0.';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _satuan,
                    decoration: const InputDecoration(
                      labelText: 'Satuan',
                    ),
                    items: _satuanPilihan.map((satuan) {
                      return DropdownMenuItem(
                        value: satuan,
                        child: Text(satuan),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _satuan = value);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _hargaController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Harga per satuan (opsional)',
                hintText: 'Contoh: 15000',
                prefixIcon: Icon(Icons.payments_outlined),
              ),
              validator: (value) {
                final teks = value?.trim() ?? '';
                if (teks.isEmpty) return null;

                final harga = double.tryParse(teks);
                if (harga == null || harga < 0) {
                  return 'Masukkan harga yang valid.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.shopping_bag_outlined),
              title: const Text('Tanggal pembelian'),
              subtitle: Text(_formatTanggal(_tanggalPembelian)),
              trailing: const Icon(Icons.calendar_month_rounded),
              onTap: () => _pilihTanggal(tanggalKedaluwarsa: false),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_available_rounded),
              title: const Text('Tanggal kedaluwarsa'),
              subtitle: Text(
                _tanggalKedaluwarsa == null
                    ? 'Belum ditentukan'
                    : _formatTanggal(_tanggalKedaluwarsa!),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_tanggalKedaluwarsa != null)
                    IconButton(
                      tooltip: 'Hapus tanggal',
                      onPressed: () {
                        setState(() => _tanggalKedaluwarsa = null);
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
                  const Icon(Icons.calendar_month_rounded),
                ],
              ),
              onTap: () => _pilihTanggal(tanggalKedaluwarsa: true),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _catatanController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                hintText: 'Contoh: Simpan di lemari es',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _menyimpan ? null : _simpanMakanan,
              icon: _menyimpan
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_menyimpan ? 'Menyimpan...' : 'Simpan Makanan'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
