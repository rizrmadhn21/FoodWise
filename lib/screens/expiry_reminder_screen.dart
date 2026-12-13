import 'package:flutter/material.dart';

import '../services/expiry_notification_service.dart';
import '../theme/app_theme.dart';
import 'reminder_settings_screen.dart';

class ExpiryReminderScreen extends StatefulWidget {
  const ExpiryReminderScreen({super.key});

  @override
  State<ExpiryReminderScreen> createState() => _ExpiryReminderScreenState();
}

class _ExpiryReminderScreenState extends State<ExpiryReminderScreen> {
  List<ExpiringFoodEntry> _entries = [];
  bool _memuat = true;
  bool _izinNotifikasi = false;
  bool _pengingatAktif = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muatData();
  }

  Future<void> _muatData() async {
    try {
      final service = ExpiryNotificationService.instance;
      final settings = await service.loadSettings();
      final izin = await service.notificationsAllowed();
      final entries = await service.loadExpiringEntries();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _izinNotifikasi = izin;
        _pengingatAktif = settings.enabled && izin;
        _error = null;
        _memuat = false;
      });
    } catch (error) {
      debugPrint('Gagal memuat ringkasan pengingat: $error');
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _memuat = false;
      });
    }
  }

  Future<void> _bukaPengaturan() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const ReminderSettingsScreen()),
    );
    if (mounted) await _muatData();
  }

  String _formatJumlah(double value) => value == value.truncateToDouble()
      ? value.toInt().toString()
      : value.toString();

  int _selisihHari(DateTime expiry) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(expiry.year, expiry.month, expiry.day);
    return date.difference(today).inDays;
  }

  String _statusTanggal(DateTime expiry) {
    final days = _selisihHari(expiry);
    if (days < 0) return 'Terlambat ${days.abs()} hari';
    if (days == 0) return 'Hari ini';
    return '$days hari lagi';
  }

  String _saran(DateTime expiry) {
    final days = _selisihHari(expiry);
    if (days <= 3) return 'Segera konsumsi';
    if (days <= 7) return 'Rencanakan menu';
    return 'Pantau stok secara berkala';
  }

  Color _warnaStatus(int days, {required bool darkMode}) {
    if (days <= 3) {
      return darkMode ? const Color(0xFFEF9A9A) : const Color(0xFFC62828);
    }
    if (days <= 7) {
      return darkMode ? const Color(0xFFFFD54F) : const Color(0xFFF9A825);
    }
    return darkMode ? const Color(0xFF81C784) : const Color(0xFF2E7D32);
  }

  IconData _ikonStatus(int days) {
    if (days <= 3) return Icons.warning_rounded;
    if (days <= 7) return Icons.notifications_active_rounded;
    return Icons.check_circle_rounded;
  }

  String _formatTanggal(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;
    final jumlahMakanan = _entries.map((entry) => entry.foodId).toSet().length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengingat kedaluwarsa'),
        actions: [
          IconButton(
            tooltip: 'Pengaturan pengingat',
            onPressed: _bukaPengaturan,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _stateError()
          : RefreshIndicator(
              onRefresh: _muatData,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  Text(
                    'Pantau makanan sebelum terlambat.',
                    style: TextStyle(
                      color: warna.onSurfaceVariant,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _ringkasan(jumlahMakanan),
                  const SizedBox(height: 24),
                  if (_entries.isNotEmpty) ...[
                    Text(
                      'Makanan perlu perhatian',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    for (final entry in _entries) ...[
                      _kartuMakanan(entry),
                      const SizedBox(height: 10),
                    ],
                  ] else
                    _kosong(),
                  const SizedBox(height: 20),
                  _infoLokal(),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 58,
                    child: FilledButton(
                      onPressed: _bukaPengaturan,
                      child: const Text('Atur pengingat'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _ringkasan(int jumlahMakanan) {
    final warna = Theme.of(context).colorScheme;
    final darkMode = Theme.of(context).brightness == Brightness.dark;
    final title = !_pengingatAktif
        ? 'Pengingat tidak aktif'
        : '$jumlahMakanan makanan perlu perhatian';
    final description = !_izinNotifikasi
        ? 'Izinkan notifikasi FoodWise di pengaturan aplikasi Android.'
        : !_pengingatAktif
        ? 'Aktifkan pengingat lokal untuk menerima pemberitahuan.'
        : 'Periksa dan gunakan lebih awal.';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: darkMode ? warna.primaryContainer : null,
        gradient: darkMode
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTheme.softGreenGradient[0],
                  AppTheme.softGreenGradient[1],
                ],
              ),
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      ),
      child: Row(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: warna.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.spa_outlined, color: warna.primary, size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: darkMode ? warna.onPrimaryContainer : warna.primary,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: TextStyle(
                    color: darkMode ? warna.onPrimaryContainer : warna.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kartuMakanan(ExpiringFoodEntry entry) {
    final warna = Theme.of(context).colorScheme;
    final days = _selisihHari(entry.expiryDate);
    final statusColor = _warnaStatus(
      days,
      darkMode: Theme.of(context).brightness == Brightness.dark,
    );
    final statusBackground = statusColor.withValues(alpha: 0.14);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: warna.surface,
        border: Border.all(color: warna.outlineVariant),
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: statusBackground,
              shape: BoxShape.circle,
            ),
            child: Icon(_ikonStatus(days), color: statusColor, size: 30),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.foodName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_formatJumlah(entry.quantity)} ${entry.unit}',
                  style: TextStyle(color: warna.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                Text(
                  _saran(entry.expiryDate),
                  style: TextStyle(color: warna.onSurfaceVariant),
                ),
                const SizedBox(height: 4),
                Text(
                  'Kedaluwarsa ${_formatTanggal(entry.expiryDate)}',
                  style: TextStyle(color: warna.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            constraints: const BoxConstraints(minWidth: 84),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              color: statusBackground,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              _statusTanggal(entry.expiryDate),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: statusColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoLokal() {
    final warna = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: warna.surface,
        border: Border.all(color: warna.outlineVariant),
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pengingat lokal',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text(
            'Notifikasi di perangkat membantu kamu mengingat tanggal kedaluwarsa.',
          ),
        ],
      ),
    );
  }

  Widget _kosong() {
    final warna = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: warna.surface,
        border: Border.all(color: warna.outlineVariant),
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      ),
      child: const Column(
        children: [
          Icon(Icons.notifications_none_rounded, size: 42),
          SizedBox(height: 10),
          Text('Belum ada makanan dengan tanggal kedaluwarsa aktif.'),
        ],
      ),
    );
  }

  Widget _stateError() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, size: 44),
          const SizedBox(height: 12),
          const Text('Ringkasan pengingat gagal dimuat.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: _muatData, child: const Text('Coba lagi')),
        ],
      ),
    ),
  );
}
