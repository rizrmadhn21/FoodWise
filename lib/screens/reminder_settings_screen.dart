import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../theme/app_theme.dart';
import '../services/expiry_notification_service.dart';

class ReminderSettingsScreen extends StatefulWidget {
  const ReminderSettingsScreen({super.key});

  @override
  State<ReminderSettingsScreen> createState() => _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState extends State<ReminderSettingsScreen> {
  ExpiryReminderSettings _settings = const ExpiryReminderSettings();
  bool _memuat = true;
  bool _izinNotifikasi = false;
  bool _alarmPresisi = false;
  bool _menyimpan = false;

  @override
  void initState() {
    super.initState();
    _muatPengaturan();
  }

  Future<void> _muatPengaturan() async {
    final service = ExpiryNotificationService.instance;
    try {
      final settings = await service.loadSettings();
      final notificationsAllowed = await service.notificationsAllowed();
      final exactAllowed = await service.exactAlarmsAllowed();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _izinNotifikasi = notificationsAllowed;
        _alarmPresisi = exactAllowed;
        _memuat = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _memuat = false);
    }
  }

  Future<void> _pilihWaktu() async {
    final hasil = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _settings.hour, minute: _settings.minute),
      helpText: 'Pilih waktu notifikasi',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (hasil == null || !mounted) return;
    setState(() {
      _settings = _settings.copyWith(hour: hasil.hour, minute: hasil.minute);
    });
  }

  Future<void> _simpan() async {
    setState(() => _menyimpan = true);
    try {
      final izin = await ExpiryNotificationService.instance.saveSettings(
        _settings,
      );
      final alarmPresisi = await ExpiryNotificationService.instance
          .exactAlarmsAllowed();
      if (!mounted) return;
      setState(() {
        _izinNotifikasi = izin;
        _alarmPresisi = alarmPresisi;
      });
      final pesan = !_settings.enabled
          ? 'Pengingat berhasil dinonaktifkan.'
          : !izin
          ? 'Pengingat tidak aktif. Izinkan notifikasi FoodWise di pengaturan aplikasi Android.'
          : !alarmPresisi
          ? 'Pengaturan tersimpan. Notifikasi aktif, tetapi mungkin sedikit terlambat.'
          : 'Pengaturan pengingat berhasil disimpan.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(pesan)));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan pengaturan: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  String get _formatWaktu =>
      '${_settings.hour.toString().padLeft(2, '0')}.'
      '${_settings.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan pengingat')),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: SizedBox(
          height: 56,
          child: FilledButton(
            onPressed: _memuat || _menyimpan ? null : _simpan,
            child: _menyimpan
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Simpan pengaturan'),
          ),
        ),
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  'Notifikasi kedaluwarsa',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'Atur kapan FoodWise mengingatkanmu.',
                  style: TextStyle(color: warna.onSurfaceVariant, fontSize: 15),
                ),
                const SizedBox(height: 28),
                _card(
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Aktifkan pengingat',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text('Notifikasi lokal di perangkat ini'),
                    value: _settings.enabled,
                    onChanged: (value) => setState(
                      () => _settings = _settings.copyWith(enabled: value),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Jadwal pengingat',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                _pilihanJadwal(
                  judul: 'Saat 3 hari sebelum',
                  keterangan: 'Mengingatkan lebih awal',
                  value: _settings.threeDaysBefore,
                  onChanged: (value) => setState(
                    () =>
                        _settings = _settings.copyWith(threeDaysBefore: value),
                  ),
                ),
                const SizedBox(height: 10),
                _pilihanJadwal(
                  judul: 'Saat 1 hari sebelum',
                  keterangan: 'Pengingat tambahan',
                  value: _settings.oneDayBefore,
                  onChanged: (value) => setState(
                    () => _settings = _settings.copyWith(oneDayBefore: value),
                  ),
                ),
                const SizedBox(height: 10),
                _pilihanJadwal(
                  judul: 'Pada hari kedaluwarsa',
                  keterangan: 'Pengingat hari terakhir',
                  value: _settings.expiryDay,
                  onChanged: (value) => setState(
                    () => _settings = _settings.copyWith(expiryDay: value),
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'Waktu notifikasi',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                _card(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      _formatWaktu,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    trailing: Icon(
                      Icons.schedule_rounded,
                      color: warna.primary,
                    ),
                    onTap: _pilihWaktu,
                  ),
                ),
                const SizedBox(height: 24),
                _catatanIzin(warna),
              ],
            ),
    );
  }

  Widget _pilihanJadwal({
    required String judul,
    required String keterangan,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return _card(
      child: CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.trailing,
        title: Text(judul, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(keterangan),
        value: value,
        onChanged: _settings.enabled
            ? (value) => onChanged(value ?? false)
            : null,
      ),
    );
  }

  Widget _card({required Widget child}) {
    final warna = Theme.of(context).colorScheme;
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: warna.outlineVariant),
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: child,
      ),
    );
  }

  Widget _catatanIzin(ColorScheme warna) {
    final izinDitolak = _settings.enabled && !_izinNotifikasi;
    final exactDenied = _settings.enabled && _izinNotifikasi && !_alarmPresisi;
    final background = izinDitolak || exactDenied
        ? warna.errorContainer
        : warna.primaryContainer;
    final foreground = izinDitolak || exactDenied
        ? warna.onErrorContainer
        : warna.onPrimaryContainer;
    final judul = izinDitolak
        ? 'Izin notifikasi belum aktif'
        : exactDenied
        ? 'Waktu notifikasi'
        : 'Catatan';
    final isi = izinDitolak
        ? 'Pengingat tidak aktif. Izinkan notifikasi FoodWise di pengaturan aplikasi Android.'
        : exactDenied
        ? 'Izin alarm presisi tidak aktif. Notifikasi tetap dijadwalkan, tetapi waktunya mungkin sedikit terlambat.'
        : 'Pastikan izin notifikasi FoodWise aktif di pengaturan Android.';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            judul,
            style: TextStyle(color: foreground, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(isi, style: TextStyle(color: foreground)),
          if (izinDitolak) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () async {
                  final plugin = FlutterLocalNotificationsPlugin()
                      .resolvePlatformSpecificImplementation<
                        AndroidFlutterLocalNotificationsPlugin
                      >();
                  await plugin?.openAppNotificationSettings();
                  await _muatPengaturan();
                },
                icon: const Icon(Icons.settings_outlined),
                label: const Text('Pengaturan aplikasi'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
