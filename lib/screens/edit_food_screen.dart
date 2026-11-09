
import 'package:flutter/material.dart';

import '../database/database_helper.dart';

class EditFoodScreen extends StatefulWidget {
  final Map<String, dynamic> makanan;

  const EditFoodScreen({
    super.key,
    required this.makanan,
  });

  @override
  State<EditFoodScreen> createState() => _EditFoodScreenState();
}

class _EditFoodScreenState extends State<EditFoodScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _catatanController;

  List<Map<String, dynamic>> _kategori = [];
  int? _kategoriId;
  bool _memuat = true;
  bool _menyimpan = false;

  @override
  void initState() {
    super.initState();
    _namaController = TextEditingController(
      text: widget.makanan['name']?.toString() ?? '',
    );
    _catatanController = TextEditingController(
      text: widget.makanan['notes']?.toString() ?? '',
    );
    _kategoriId = widget.makanan['category_id'] as int?;
    _muatKategori();
  }

  Future<void> _muatKategori() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final hasil = await db.query(
        'food_categories',
        orderBy: 'name COLLATE NOCASE ASC',
      );

      if (!mounted) return;

      setState(() {
        _kategori = hasil;
        if (!_kategori.any((item) => item['id'] == _kategoriId)) {
          _kategoriId = null;
        }
        _memuat = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _memuat = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat kategori: $e')),
      );
    }
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _menyimpan = true);

    try {
      final db = await DatabaseHelper.instance.database;

      final hasil = await db.update(
        'food_items',
        {
          'name': _namaController.text.trim(),
          'category_id': _kategoriId,
          'notes': _catatanController.text.trim().isEmpty
              ? null
              : _catatanController.text.trim(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ? AND is_archived = 0',
        whereArgs: [widget.makanan['id']],
      );

      if (!mounted) return;

      if (hasil == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Makanan tidak ditemukan atau sudah diarsipkan.'),
          ),
        );
        return;
      }

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengedit makanan: $e')),
      );
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Edit Makanan',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  TextFormField(
                    controller: _namaController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama makanan *',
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
                  DropdownButtonFormField<int>(
                    initialValue: _kategoriId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Kategori',
                      prefixIcon: Icon(Icons.category_rounded),
                    ),
                    items: _kategori.map((item) {
                      return DropdownMenuItem<int>(
                        value: item['id'] as int,
                        child: Text(item['name'].toString()),
                      );
                    }).toList(),
                    onChanged: _menyimpan
                        ? null
                        : (value) => setState(() => _kategoriId = value),
                    validator: (value) {
                      if (value == null) {
                        return 'Pilih kategori makanan.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _catatanController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Catatan (opsional)',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    onPressed: _menyimpan ? null : _simpan,
                    icon: _menyimpan
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.save_rounded),
                    label: Text(
                      _menyimpan ? 'Menyimpan...' : 'Simpan Perubahan',
                    ),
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
