import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodwise/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory databaseDirectory;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    databaseDirectory = await Directory.systemTemp.createTemp(
      'foodwise_category_migration_',
    );
    await databaseFactory.setDatabasesPath(databaseDirectory.path);
    final databaseV3 = await databaseFactory.openDatabase(
      '${databaseDirectory.path}${Platform.pathSeparator}foodwise.db',
      options: OpenDatabaseOptions(
        version: 3,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE food_categories (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL UNIQUE,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE food_items (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              category_id INTEGER,
              name TEXT NOT NULL,
              notes TEXT,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL,
              is_archived INTEGER NOT NULL DEFAULT 0,
              FOREIGN KEY (category_id) REFERENCES food_categories(id)
                ON DELETE SET NULL
            )
          ''');
          await db.insert('food_categories', {
            'id': 41,
            'name': 'Sayur',
            'created_at': '2026-01-01',
          });
          await db.insert('food_categories', {
            'id': 73,
            'name': ' Roti & bakery ',
            'created_at': '2026-01-01',
          });
          await db.insert('food_items', {
            'id': 91,
            'category_id': 41,
            'name': 'Bayam lama',
            'created_at': '2026-01-01',
            'updated_at': '2026-01-01',
          });
        },
      ),
    );
    await databaseV3.close();
  });

  tearDown(() async {
    await (await DatabaseHelper.instance.database).close();
    await databaseDirectory.delete(recursive: true);
  });

  test(
    'migrasi v3 mempertahankan ID dan relasi lalu menambah kategori hilang',
    () async {
      final db = await DatabaseHelper.instance.database;
      final kategoriLama = await db.query(
        'food_categories',
        where: 'id = ?',
        whereArgs: [41],
      );
      final kategoriBakery = await db.query(
        'food_categories',
        where: 'id = ?',
        whereArgs: [73],
      );
      final relasiLama = await db.query(
        'food_items',
        where: 'id = ?',
        whereArgs: [91],
      );
      final bakeryRows = await db.rawQuery(
        "SELECT id FROM food_categories WHERE lower(trim(name)) = lower(?)",
        ['Roti & bakery'],
      );
      final bumbuRows = await db.query(
        'food_categories',
        where: 'name = ?',
        whereArgs: ['Bumbu dapur'],
      );

      expect(kategoriLama.single['name'], 'Sayur');
      expect(kategoriBakery.single['name'], ' Roti & bakery ');
      expect(relasiLama.single['category_id'], 41);
      expect(bakeryRows, hasLength(1));
      expect(bakeryRows.single['id'], 73);
      expect(bumbuRows, hasLength(1));
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    },
  );
}
