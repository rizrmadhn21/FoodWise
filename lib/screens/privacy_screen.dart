import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privasi')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppTheme.greenGradient,
              ),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.privacy_tip_outlined,
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Informasi privasi',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          const _PrivacyItem(
            title: 'Data makanan',
            description:
                'Data kategori, stok, batch, dan riwayat FoodWise tetap '
                'disimpan secara lokal di perangkat.',
          ),
          const _PrivacyItem(
            title: 'Akun',
            description:
                'Autentikasi email dan password dikelola oleh Supabase Auth. '
                'FoodWise tidak menyimpan password.',
          ),
          const _PrivacyItem(
            title: 'Koneksi layanan',
            description:
                'Supabase Auth aktif untuk akun. Sinkronisasi data stok ke cloud '
                'belum aktif; data makanan tetap disimpan lokal.',
          ),
          const _PrivacyItem(
            title: 'Pengingat',
            description:
                'Preferensi pengingat kedaluwarsa dikelola secara lokal dan '
                'tidak dihapus saat Anda keluar dari akun.',
          ),
        ],
      ),
    );
  }
}

class _PrivacyItem extends StatelessWidget {
  const _PrivacyItem({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(description),
          ],
        ),
      ),
    );
  }
}
