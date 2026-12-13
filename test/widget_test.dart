import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodwise/main.dart';
import 'package:foodwise/database/database_helper.dart';
import 'package:foodwise/screens/add_food_screen.dart';
import 'package:foodwise/screens/food_detail_screen.dart';
import 'package:foodwise/screens/food_waste_history_screen.dart';
import 'package:foodwise/screens/food_waste_statistics_screen.dart';
import 'package:foodwise/services/auth_service.dart';
import 'package:foodwise/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_auth_service.dart';

late Directory _databaseDirectory;
late FakeAuthService _authService;

Future<int> _buatMakananDenganBatch({
  double jumlah = 5,
  String nama = 'Makanan tes',
  required String tanggalKedaluwarsa,
}) async {
  final helper = DatabaseHelper.instance;
  final database = await helper.database;
  final kategori = (await database.query('food_categories')).first;
  final foodId = await helper.tambahMakanan(
    nama: nama,
    kategoriId: kategori['id'] as int,
  );

  return helper.tambahBatchMakanan(
    foodItemId: foodId,
    jumlah: jumlah,
    satuan: 'kg',
    tanggalPembelian: '2026-11-01',
    tanggalKedaluwarsa: tanggalKedaluwarsa,
  );
}

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    _databaseDirectory = await Directory.systemTemp.createTemp(
      'foodwise_night1_test_',
    );
    await databaseFactory.setDatabasesPath(_databaseDirectory.path);
  });

  setUp(() async {
    _authService = FakeAuthService(onboardingComplete: true, loggedIn: true);
    SharedPreferences.setMockInitialValues({
      SupabaseAuthService.onboardingCompleteKey: true,
    });
    final database = await DatabaseHelper.instance.database;
    await database.delete('food_waste_logs');
    await database.delete('food_batches');
    await database.delete('food_items');
  });

  tearDownAll(() async {
    await (await DatabaseHelper.instance.database).close();
    await _databaseDirectory.delete(recursive: true);
  });

  testWidgets('FoodWise menampilkan lima tujuan dan dialog Scan', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(FoodWiseApp(authService: _authService));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('foodwise'), findsOneWidget);
    expect(find.text('Ringkasan Stok'), findsOneWidget);
    expect(find.text('Pemeriksaan database'), findsNothing);
    expect(find.text('Tambah makanan'), findsOneWidget);
    expect(find.text('Gunakan'), findsOneWidget);
    expect(find.text('Catat sampah'), findsOneWidget);
    expect(find.text('Scan'), findsNothing);
    expect(find.text('SCAN'), findsOneWidget);

    for (final label in ['Beranda', 'Kategori', 'Stok', 'Statistik']) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('Riwayat Sampah'), findsNothing);

    await tester.tap(find.text('Kategori').last);
    await tester.pumpAndSettle();
    expect(find.text('Kategori'), findsWidgets);
    await tester.tap(find.text('Stok').last);
    await tester.pumpAndSettle();
    expect(find.text('Stok Makanan'), findsOneWidget);
    await tester.tap(find.text('Statistik').last);
    await tester.pumpAndSettle();
    expect(find.text('Statistik Sampah'), findsOneWidget);
    await tester.tap(find.text('Beranda').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Scan'));
    await tester.pumpAndSettle();
    expect(find.text('Fitur Scan Segera Hadir'), findsOneWidget);
    expect(
      find.text(
        'Fitur pemindaian makanan sedang dalam tahap pengembangan dan '
        'akan tersedia pada pembaruan berikutnya.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Mengerti'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Lihat semua membuka pengingat dan Beranda hanya tampilkan 7 hari',
    (WidgetTester tester) async {
      final now = DateTime.now();
      final expired = DateTime(now.year, now.month, now.day - 1);
      final urgent = DateTime(now.year, now.month, now.day + 1);
      final attention = DateTime(now.year, now.month, now.day + 4);
      final safe = DateTime(now.year, now.month, now.day + 10);
      String asDate(DateTime date) =>
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';

      await _buatMakananDenganBatch(
        nama: 'Makanan kedaluwarsa',
        tanggalKedaluwarsa: asDate(expired),
      );
      await _buatMakananDenganBatch(
        nama: 'Makanan sangat dekat',
        tanggalKedaluwarsa: asDate(urgent),
      );
      await _buatMakananDenganBatch(
        nama: 'Makanan 4 hari',
        tanggalKedaluwarsa: asDate(attention),
      );
      await _buatMakananDenganBatch(
        nama: 'Makanan lebih dari 7 hari',
        tanggalKedaluwarsa: asDate(safe),
      );

      await tester.pumpWidget(FoodWiseApp(authService: _authService));
      await tester.pump(const Duration(seconds: 1));
      await tester.ensureVisible(find.text('Lihat semua'));
      await tester.pumpAndSettle();
      expect(find.text('Makanan kedaluwarsa'), findsNothing);
      expect(find.text('Makanan sangat dekat'), findsOneWidget);
      expect(find.text('Makanan 4 hari'), findsOneWidget);
      expect(find.text('Makanan lebih dari 7 hari'), findsNothing);
      await tester.tap(find.text('Lihat semua'));
      await tester.pumpAndSettle();

      expect(find.text('Pengingat kedaluwarsa'), findsOneWidget);
      expect(find.text('Makanan kedaluwarsa'), findsNothing);
      expect(find.text('Makanan sangat dekat'), findsOneWidget);
      expect(find.text('Makanan 4 hari'), findsOneWidget);
      expect(find.text('Makanan lebih dari 7 hari'), findsOneWidget);
      expect(find.byIcon(Icons.warning_rounded), findsOneWidget);
      expect(find.byIcon(Icons.notifications_active_rounded), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('menu Beranda membuka Riwayat dan info Pengaturan', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(FoodWiseApp(authService: _authService));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('foodwise'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Riwayat Sampah'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Sampah'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('foodwise'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pengaturan'));
    await tester.pumpAndSettle();
    expect(find.text('Akun dan aplikasi'), findsOneWidget);
    expect(find.text('Pengingat kedaluwarsa'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('foodwise'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pengingat Kedaluwarsa'));
    await tester.pumpAndSettle();
    expect(find.text('Pengingat kedaluwarsa'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('Atur pengingat'), findsOneWidget);

    await tester.tap(find.text('Atur pengingat'));
    await tester.pumpAndSettle();
    expect(find.text('Pengaturan pengingat'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -420));
    await tester.pumpAndSettle();
    expect(find.text('Saat 3 hari sebelum'), findsOneWidget);
    expect(find.text('Saat 1 hari sebelum'), findsOneWidget);
    expect(find.text('Pada hari kedaluwarsa'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('aksi Tambah, Gunakan, dan Catat Sampah membuka alur tersedia', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(FoodWiseApp(authService: _authService));
    await tester.pump(const Duration(seconds: 1));

    await tester.ensureVisible(find.text('Tambah makanan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah makanan'));
    await tester.pumpAndSettle();
    expect(find.text('Kategori'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Gunakan'));
    await tester.pumpAndSettle();
    expect(find.text('Stok Makanan'), findsOneWidget);
    await tester.tap(find.text('Beranda').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Catat sampah'));
    await tester.pumpAndSettle();
    expect(find.text('Stok Makanan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'kategori gabungan menghitung, membuka makanan, dan meminta pilihan kategori',
    (WidgetTester tester) async {
      final db = await DatabaseHelper.instance.database;
      final sayur = (await db.query(
        'food_categories',
        where: 'name = ?',
        whereArgs: ['Sayur'],
      )).single;
      final buah = (await db.query(
        'food_categories',
        where: 'name = ?',
        whereArgs: ['Buah'],
      )).single;
      final foodSayur = await DatabaseHelper.instance.tambahMakanan(
        nama: 'Bayam kategori',
        kategoriId: sayur['id'] as int,
      );
      await DatabaseHelper.instance.tambahBatchMakanan(
        foodItemId: foodSayur,
        jumlah: 2,
        satuan: 'ikat',
        tanggalPembelian: '2026-11-01',
      );
      await DatabaseHelper.instance.tambahMakanan(
        nama: 'Apel kategori',
        kategoriId: buah['id'] as int,
      );

      await tester.pumpWidget(FoodWiseApp(authService: _authService));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Kategori').last);
      await tester.pumpAndSettle();

      expect(find.text('Kategori'), findsWidgets);
      await tester.enterText(find.byType(TextField).first, 'Sayur & buah');
      await tester.pumpAndSettle();
      expect(find.text('Sayur & buah'), findsNWidgets(2));
      expect(find.text('2 item'), findsOneWidget);
      await tester.ensureVisible(find.text('Sayur & buah').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sayur & buah').last);
      await tester.pumpAndSettle();
      expect(find.text('Bayam kategori'), findsOneWidget);
      expect(find.text('Apel kategori'), findsOneWidget);
      expect(find.text('Makanan dalam kategori ini'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);

      await tester.tap(find.text('Bayam kategori'));
      await tester.pumpAndSettle();
      expect(find.text('Detail Makanan'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tambah Makanan'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih kategori makanan'), findsOneWidget);
      expect(find.text('Sayur'), findsOneWidget);
      expect(find.text('Buah'), findsOneWidget);
      await tester.tap(find.text('Buah'));
      await tester.pumpAndSettle();
      expect(find.text('Kategori: Buah'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'stok mengelompokkan batch, memfilter status, dan membuka detail',
    (WidgetTester tester) async {
      final db = await DatabaseHelper.instance.database;
      final kategori = (await db.query(
        'food_categories',
        where: 'name = ?',
        whereArgs: ['Sayur'],
      )).single;
      final foodId = await DatabaseHelper.instance.tambahMakanan(
        nama: 'Bayam Night 4',
        kategoriId: kategori['id'] as int,
        catatan: 'Simpan di lemari es.',
      );
      await DatabaseHelper.instance.tambahBatchMakanan(
        foodItemId: foodId,
        jumlah: 2,
        satuan: 'kg',
        tanggalPembelian: '2026-11-01',
        tanggalKedaluwarsa: '2026-11-30',
      );
      await DatabaseHelper.instance.tambahBatchMakanan(
        foodItemId: foodId,
        jumlah: 3,
        satuan: 'pcs',
        tanggalPembelian: '2026-11-02',
      );
      final habisId = await DatabaseHelper.instance.tambahMakanan(
        nama: 'Bayam habis Night 4',
        kategoriId: kategori['id'] as int,
      );
      await DatabaseHelper.instance.tambahBatchMakanan(
        foodItemId: habisId,
        jumlah: 0,
        satuan: 'ikat',
        tanggalPembelian: '2026-11-01',
      );

      await tester.pumpWidget(FoodWiseApp(authService: _authService));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Stok').last);
      await tester.pumpAndSettle();

      expect(find.text('2 makanan'), findsOneWidget);
      expect(find.text('Jumlah: 2 kg · 3 pcs'), findsOneWidget);
      expect(find.text('Segera habis'), findsOneWidget);
      expect(
        find.text('Minimum stock belum diatur; filter ini belum tersedia.'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Habis'));
      await tester.pumpAndSettle();
      expect(find.text('Bayam habis Night 4'), findsOneWidget);
      expect(find.text('Bayam Night 4'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Tersedia'));
      await tester.pumpAndSettle();
      expect(find.text('Bayam Night 4'), findsOneWidget);
      expect(find.text('Bayam habis Night 4'), findsNothing);
      await tester.tap(find.text('Bayam Night 4'));
      await tester.pumpAndSettle();

      expect(find.text('Ringkasan stok'), findsOneWidget);
      expect(find.text('2 kg · 3 pcs'), findsOneWidget);
      expect(find.text('2 batch'), findsOneWidget);
      await tester.drag(find.byType(ListView).last, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(find.text('Simpan di lemari es.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'kategori, pencatatan sampah, riwayat, dan statistik konsisten',
    () async {
      final helper = DatabaseHelper.instance;
      final database = await helper.database;
      final categories = await database.query('food_categories');
      expect(categories, hasLength(10));

      final foodId = await helper.tambahMakanan(
        nama: 'Bayam tes',
        kategoriId: categories.first['id'] as int,
      );
      final batchId = await helper.tambahBatchMakanan(
        foodItemId: foodId,
        jumlah: 5,
        satuan: 'kg',
        tanggalPembelian: '2026-11-01',
        tanggalKedaluwarsa: '2026-11-20',
        hargaPerSatuan: 2,
      );

      final relasi = await database.rawQuery(
        '''
      SELECT c.name AS category_name
      FROM food_items f
      JOIN food_categories c ON c.id = f.category_id
      WHERE f.id = ?
      ''',
        [foodId],
      );
      expect(relasi.single['category_name'], categories.first['name']);

      await helper.catatSampahMakanan(
        foodItemId: foodId,
        foodBatchId: batchId,
        namaMakanan: 'Bayam tes',
        jumlah: 1.5,
        satuan: 'kg',
        alasan: 'Layak makan menurun',
      );

      final batch = await database.query(
        'food_batches',
        columns: ['quantity'],
        where: 'id = ?',
        whereArgs: [batchId],
      );
      expect((batch.single['quantity'] as num).toDouble(), 3.5);

      final history = await helper.ambilRiwayatSampahMakanan();
      expect(history, hasLength(1));
      expect(history.single['food_name'], 'Bayam tes');
      expect((history.single['estimated_loss'] as num).toDouble(), 3);

      final stats = await helper.ambilStatistikSampahMakanan();
      expect((stats['total_catatan'] as num).toInt(), 1);
      expect((stats['total_jumlah'] as num).toDouble(), 1.5);
      expect((stats['total_kerugian'] as num).toDouble(), 3);

      await expectLater(
        helper.catatSampahMakanan(
          foodItemId: foodId,
          foodBatchId: batchId,
          namaMakanan: 'Bayam tes',
          jumlah: 4,
          satuan: 'kg',
          alasan: 'Layak makan menurun',
        ),
        throwsA(isA<StateError>()),
      );
      expect((await database.query('food_waste_logs')).length, 1);
      expect(
        (await database.rawQuery('PRAGMA foreign_key_check')).isEmpty,
        isTrue,
      );

      final foodTanpaHarga = await helper.tambahMakanan(
        nama: 'Makanan tanpa harga',
        kategoriId: categories.first['id'] as int,
      );
      final batchTanpaHarga = await helper.tambahBatchMakanan(
        foodItemId: foodTanpaHarga,
        jumlah: 2,
        satuan: 'pcs',
        tanggalPembelian: '2026-11-03',
      );
      await helper.catatSampahMakanan(
        foodItemId: foodTanpaHarga,
        foodBatchId: batchTanpaHarga,
        namaMakanan: 'Makanan tanpa harga',
        jumlah: 1,
        satuan: 'pcs',
        alasan: 'Basi atau rusak',
      );
      final logTanpaHarga = await database.query(
        'food_waste_logs',
        columns: ['estimated_loss'],
        where: 'food_batch_id = ?',
        whereArgs: [batchTanpaHarga],
      );
      expect(logTanpaHarga.single['estimated_loss'], isNull);
      final stokTanpaHarga = await database.query(
        'food_batches',
        columns: ['quantity'],
        where: 'id = ?',
        whereArgs: [batchTanpaHarga],
      );
      expect((stokTanpaHarga.single['quantity'] as num).toDouble(), 1);
    },
  );

  testWidgets('Batal tidak mengubah stok dan Gunakan mengurangi sekali', (
    WidgetTester tester,
  ) async {
    final batchId = await _buatMakananDenganBatch(
      tanggalKedaluwarsa: '2026-11-20',
    );
    final database = await DatabaseHelper.instance.database;
    final storedBatch = await database.query(
      'food_batches',
      columns: ['food_item_id'],
      where: 'id = ?',
      whereArgs: [batchId],
    );
    final foodId = storedBatch.single['food_item_id'] as int;
    final batchLain = await DatabaseHelper.instance.tambahBatchMakanan(
      foodItemId: foodId,
      jumlah: 9,
      satuan: 'kg',
      tanggalPembelian: '2026-11-02',
      tanggalKedaluwarsa: '2026-11-30',
    );
    final detail = FoodDetailScreen(
      foodId: foodId,
      foodName: 'Makanan tes',
      categoryName: 'Sayur',
    );

    await expectLater(
      DatabaseHelper.instance.gunakanBatch(
        foodItemId: foodId,
        foodBatchId: batchId,
        jumlah: 1,
        satuan: 'pcs',
      ),
      throwsA(isA<StateError>()),
    );

    await tester.pumpWidget(MaterialApp(home: detail));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Gunakan Makanan'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Batal'));
    await tester.pumpAndSettle();

    var batch = await database.query(
      'food_batches',
      columns: ['quantity'],
      where: 'id = ?',
      whereArgs: [batchId],
    );
    expect((batch.single['quantity'] as num).toDouble(), 5);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Gunakan Makanan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '20');
    await tester.tap(
      find.widgetWithText(FilledButton, 'Konfirmasi penggunaan'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Jumlah melebihi stok tersedia.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '2');
    await tester.enterText(
      find.byType(TextFormField).last,
      'untuk makan malam',
    );
    await tester.tap(
      find.widgetWithText(FilledButton, 'Konfirmasi penggunaan'),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();

    batch = await database.query(
      'food_batches',
      columns: ['quantity'],
      where: 'id = ?',
      whereArgs: [batchId],
    );
    expect((batch.single['quantity'] as num).toDouble(), 3);
    final batchLainTersimpan = await database.query(
      'food_batches',
      columns: ['quantity'],
      where: 'id = ?',
      whereArgs: [batchLain],
    );
    expect((batchLainTersimpan.single['quantity'] as num).toDouble(), 9);
    final food = await database.query(
      'food_items',
      columns: ['notes'],
      where: 'id = ?',
      whereArgs: [foodId],
    );
    expect(food.single['notes'], isNull);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MaterialApp(home: detail));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(find.text('3 kg'), findsOneWidget);
    expect(find.text('12 kg'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Catat Sampah membatalkan tanpa perubahan dan menyimpan estimasi',
    (WidgetTester tester) async {
      final helper = DatabaseHelper.instance;
      final database = await helper.database;
      final categories = await database.query('food_categories');
      final foodId = await helper.tambahMakanan(
        nama: 'Bayam untuk sampah',
        kategoriId: categories.first['id'] as int,
      );
      final batchId = await helper.tambahBatchMakanan(
        foodItemId: foodId,
        jumlah: 5,
        satuan: 'kg',
        tanggalPembelian: '2026-11-01',
        hargaPerSatuan: 2,
      );
      final detail = FoodDetailScreen(
        foodId: foodId,
        foodName: 'Bayam untuk sampah',
        categoryName: categories.first['name'] as String,
      );

      await tester.pumpWidget(MaterialApp(home: detail));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      await tester.ensureVisible(
        find.widgetWithText(OutlinedButton, 'Catat Sampah'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Catat Sampah'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '1,5');
      await tester.pumpAndSettle();
      expect(find.text('Rp 3'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Batal'));
      await tester.pumpAndSettle();

      var batch = await database.query(
        'food_batches',
        columns: ['quantity'],
        where: 'id = ?',
        whereArgs: [batchId],
      );
      expect((batch.single['quantity'] as num).toDouble(), 5);
      expect(await database.query('food_waste_logs'), isEmpty);

      await tester.ensureVisible(
        find.widgetWithText(OutlinedButton, 'Catat Sampah'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Catat Sampah'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '1,5');
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sisa makanan').last);
      await tester.pumpAndSettle();
      expect(find.text('Rp 3'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(FilledButton, 'Simpan catatan sampah'),
      );
      await tester.pumpAndSettle();

      batch = await database.query(
        'food_batches',
        columns: ['quantity'],
        where: 'id = ?',
        whereArgs: [batchId],
      );
      expect((batch.single['quantity'] as num).toDouble(), 3.5);
      final logs = await database.query(
        'food_waste_logs',
        where: 'food_batch_id = ?',
        whereArgs: [batchId],
      );
      expect(logs, hasLength(1));
      expect((logs.single['quantity'] as num).toDouble(), 1.5);
      expect(logs.single['unit'], 'kg');
      expect(logs.single['reason'], 'Sisa makanan');
      expect((logs.single['estimated_loss'] as num).toDouble(), 3);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Riwayat mengelompokkan per bulan dan membedakan estimasi NULL', (
    WidgetTester tester,
  ) async {
    final database = await DatabaseHelper.instance.database;
    await database.insert('food_waste_logs', {
      'food_name': 'Roti tawar',
      'quantity': 1,
      'unit': 'bungkus',
      'reason': 'Kedaluwarsa',
      'estimated_loss': 18000,
      'notes': 'Kemasan terbuka',
      'wasted_at': '2026-10-26T09:00:00',
      'created_at': '2026-10-26T09:00:00',
    });
    await database.insert('food_waste_logs', {
      'food_name': 'Susu UHT',
      'quantity': 2,
      'unit': 'kotak',
      'reason': 'Lupa disimpan',
      'estimated_loss': null,
      'wasted_at': '2026-11-02T09:00:00',
      'created_at': '2026-11-02T09:00:00',
    });

    await tester.pumpWidget(const MaterialApp(home: FoodWasteHistoryScreen()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Oktober 2026'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Roti tawar'), findsOneWidget);
    expect(find.text('Susu UHT'), findsOneWidget);
    expect(find.text('1 bungkus • 26 Okt'), findsOneWidget);
    expect(find.text('Rp18.000'), findsNWidgets(2));
    expect(find.text('Tidak tersedia'), findsOneWidget);
    expect(find.text('1 dari 2 catatan memiliki data harga.'), findsOneWidget);
    final detailActions = tester.widgetList<TextButton>(
      find.widgetWithText(TextButton, 'Detail'),
    );
    expect(detailActions, isNotEmpty);
    expect(detailActions.every((button) => button.onPressed == null), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Statistik menerapkan filter dan diagram dari data yang sama', (
    WidgetTester tester,
  ) async {
    final database = await DatabaseHelper.instance.database;
    final sekarang = DateTime.now();
    final tanggalLama = sekarang
        .subtract(const Duration(days: 8))
        .toIso8601String();
    final tanggalKini = sekarang.toIso8601String();

    Future<void> tambahLog({
      required String reason,
      required String wastedAt,
      double? estimatedLoss,
    }) async {
      await database.insert('food_waste_logs', {
        'food_name': 'Makanan $reason',
        'quantity': 1,
        'unit': 'pcs',
        'reason': reason,
        'estimated_loss': estimatedLoss,
        'wasted_at': wastedAt,
        'created_at': wastedAt,
      });
    }

    await tambahLog(
      reason: 'Kedaluwarsa',
      wastedAt: tanggalKini,
      estimatedLoss: 10,
    );
    await tambahLog(
      reason: 'Kedaluwarsa',
      wastedAt: tanggalKini,
      estimatedLoss: 20,
    );
    await tambahLog(reason: 'Kedaluwarsa', wastedAt: tanggalKini);
    await tambahLog(reason: 'Sisa makanan', wastedAt: tanggalKini);
    await tambahLog(reason: 'Rusak', wastedAt: tanggalLama, estimatedLoss: 999);

    await tester.pumpWidget(
      const MaterialApp(home: FoodWasteStatisticsScreen()),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.text('4'), findsWidgets);
    expect(find.text('2 dari 4 catatan memiliki data harga'), findsOneWidget);
    expect(find.text('Rp30'), findsOneWidget);
    expect(find.text('7 Hari'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byType(LineChart),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    var garis = tester.widget<LineChart>(find.byType(LineChart));
    expect(garis.data.lineBarsData.single.spots.length, 7);
    expect(
      garis.data.lineBarsData.single.spots.map((spot) => spot.y).toList(),
      [0, 0, 0, 0, 0, 0, 4],
    );

    await tester.scrollUntilVisible(
      find.text('30 Hari'),
      -500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('30 Hari'));
    await tester.pumpAndSettle();
    expect(find.text('5'), findsWidgets);
    expect(find.text('3 dari 5 catatan memiliki data harga'), findsOneWidget);
    expect(find.text('Rp1.029'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byType(LineChart),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    garis = tester.widget<LineChart>(find.byType(LineChart));
    expect(garis.data.lineBarsData.single.spots.length, 30);

    await tester.scrollUntilVisible(
      find.text('Semua Waktu'),
      -500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Semua Waktu'));
    await tester.pumpAndSettle();
    expect(find.text('5'), findsWidgets);
    expect(find.text('3 dari 5 catatan memiliki data harga'), findsOneWidget);
    expect(find.text('Rp1.029'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Alasan Pemborosan'),
      700,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Basi atau rusak'), findsOneWidget);
    expect(find.text('Kedaluwarsa'), findsOneWidget);
    expect(find.text('3 catatan · 60%'), findsOneWidget);
    expect(find.text('1 catatan · 20%'), findsNWidgets(2));
    final donat = tester.widget<PieChart>(find.byType(PieChart));
    expect(donat.data.sections.map((section) => section.value).toList(), [
      1,
      3,
      1,
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Statistik kosong menampilkan estimasi tidak tersedia', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: FoodWasteStatisticsScreen()),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.text('0'), findsOneWidget);
    expect(find.text('Tidak tersedia'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Belum ada tren yang dapat ditampilkan pada periode ini.'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(LineChart), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Belum ada data alasan pada periode ini.'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(PieChart), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Statistik tetap muat pada layar kecil dengan tema gelap', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = await DatabaseHelper.instance.database;
    final sekarang = DateTime.now().toIso8601String();
    await database.insert('food_waste_logs', {
      'food_name': 'Sayur tema gelap',
      'quantity': 1,
      'unit': 'pcs',
      'reason': 'Kedaluwarsa',
      'estimated_loss': 12000,
      'wasted_at': sekarang,
      'created_at': sekarang,
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        home: const FoodWasteStatisticsScreen(),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byType(LineChart),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(LineChart), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byType(PieChart),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(PieChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Statistik hanya dengan estimasi NULL tidak menampilkan Rp0', (
    WidgetTester tester,
  ) async {
    final database = await DatabaseHelper.instance.database;
    final sekarang = DateTime.now().toIso8601String();
    await database.insert('food_waste_logs', {
      'food_name': 'Sayur tanpa harga',
      'quantity': 1,
      'unit': 'ikat',
      'reason': 'Basi atau rusak',
      'estimated_loss': null,
      'wasted_at': sekarang,
      'created_at': sekarang,
    });

    await tester.pumpWidget(
      const MaterialApp(home: FoodWasteStatisticsScreen()),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.text('1'), findsWidgets);
    expect(find.text('0 dari 1 catatan memiliki data harga'), findsOneWidget);
    expect(find.text('Tidak tersedia'), findsOneWidget);
    expect(find.text('Rp0'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('form makanan menyediakan seluruh satuan yang didukung', (
    WidgetTester tester,
  ) async {
    final kategori = (await (await DatabaseHelper.instance.database).query(
      'food_categories',
    )).first;
    await tester.pumpWidget(
      MaterialApp(home: AddFoodScreen(kategori: kategori)),
    );

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    for (final satuan in [
      'pcs',
      'butir',
      'bungkus',
      'botol',
      'kaleng',
      'kg',
      'g',
      'liter',
      'ml',
    ]) {
      expect(find.text(satuan), findsWidgets);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit batch hanya memperbarui batch yang dipilih', (
    WidgetTester tester,
  ) async {
    final helper = DatabaseHelper.instance;
    final database = await helper.database;
    final kategori = (await database.query('food_categories')).first;
    final foodId = await helper.tambahMakanan(
      nama: 'Batch independen',
      kategoriId: kategori['id'] as int,
    );
    final batchA = await helper.tambahBatchMakanan(
      foodItemId: foodId,
      jumlah: 2,
      satuan: 'kg',
      tanggalPembelian: '2026-11-01',
      tanggalKedaluwarsa: '2026-11-20',
      hargaPerSatuan: 100,
      catatan: 'Catatan awal A',
    );
    final batchB = await helper.tambahBatchMakanan(
      foodItemId: foodId,
      jumlah: 7,
      satuan: 'pcs',
      tanggalPembelian: '2026-11-02',
      tanggalKedaluwarsa: '2026-12-20',
      hargaPerSatuan: 200,
      catatan: 'Catatan batch B',
    );
    final detail = FoodDetailScreen(
      foodId: foodId,
      foodName: 'Batch independen',
      categoryName: kategori['name'] as String,
    );

    await tester.pumpWidget(MaterialApp(home: detail));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Kelola batch').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit batch'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Batch'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), '3,5');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('g').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), '125');
    await tester.enterText(find.byType(TextFormField).at(2), 'Catatan baru A');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Perubahan'));
    await tester.pumpAndSettle();

    final rows = await database.query(
      'food_batches',
      where: 'food_item_id = ?',
      whereArgs: [foodId],
      orderBy: 'id',
    );
    expect(rows, hasLength(2));
    expect(rows[0]['id'], batchA);
    expect((rows[0]['quantity'] as num).toDouble(), 3.5);
    expect(rows[0]['unit'], 'g');
    expect((rows[0]['price_per_unit'] as num).toDouble(), 125);
    expect(rows[0]['notes'], 'Catatan baru A');
    expect(rows[0]['purchase_date'], '2026-11-01');
    expect(rows[0]['expiry_date'], '2026-11-20');
    expect(rows[1]['id'], batchB);
    expect((rows[1]['quantity'] as num).toDouble(), 7);
    expect(rows[1]['unit'], 'pcs');
    expect((rows[1]['price_per_unit'] as num).toDouble(), 200);
    expect(rows[1]['notes'], 'Catatan batch B');
    expect(rows[1]['purchase_date'], '2026-11-02');
    expect(rows[1]['expiry_date'], '2026-12-20');
    expect(rows.every((row) => row['food_item_id'] == foodId), isTrue);
    expect(find.text('3.5 g'), findsOneWidget);
    expect(find.text('2 batch'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
