import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();
  static const Uuid _uuid = Uuid();

  static const int _version = 5;
  static const String _databaseName = 'foodwise.db';

  Database? _database;

  // =========================================================
  // DATABASE INITIALIZATION
  // =========================================================

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = p.join(databasePath, _databaseName);

    return openDatabase(
      path,
      version: _version,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDatabase,
      onUpgrade: _upgradeDatabase,
    );
  }

  // =========================================================
  // CREATE DATABASE
  // =========================================================

  Future<void> _createDatabase(Database db, int version) async {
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
        is_archived INTEGER NOT NULL DEFAULT 0
          CHECK (is_archived IN (0, 1)),
        FOREIGN KEY (category_id)
          REFERENCES food_categories(id)
          ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_food_items_category
      ON food_items(category_id)
    ''');

    await db.execute('''
      CREATE INDEX idx_food_items_name
      ON food_items(name)
    ''');

    await _createFoodBatchesTable(db);
    await _createFoodWasteLogsTable(db);

    await _seedCategories(db);

    // Database baru langsung menggunakan struktur v5.
    await _migrasiSinkronisasiV5(db);
  }

  // =========================================================
  // DATABASE MIGRATION
  // =========================================================

  Future<void> _upgradeDatabase(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createFoodBatchesTable(db);
    }

    if (oldVersion < 3) {
      await _createFoodWasteLogsTable(db);
    }

    if (oldVersion < 4) {
      await _migrasiKategoriFigma(db);
    }

    if (oldVersion < 5) {
      await _migrasiSinkronisasiV5(db);
    }
  }

  // =========================================================
  // MIGRATION VERSION 5
  // =========================================================

  Future<void> _migrasiSinkronisasiV5(Database db) async {
    const tabelSinkronisasi = ['food_items', 'food_batches', 'food_waste_logs'];

    // Tambahkan kolom sinkronisasi pada setiap tabel.
    for (final tabel in tabelSinkronisasi) {
      await db.execute('ALTER TABLE $tabel ADD COLUMN sync_id TEXT');

      await db.execute('ALTER TABLE $tabel ADD COLUMN synced_at TEXT');

      await db.execute(
        'CREATE UNIQUE INDEX idx_${tabel}_sync_id '
        'ON $tabel(sync_id)',
      );
    }

    // Buat antrean sinkronisasi lokal.
    await db.execute('''
      CREATE TABLE sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL
          CHECK (entity_type IN (
            'food_items',
            'food_batches',
            'food_waste_logs'
          )),
        sync_id TEXT NOT NULL,
        operation TEXT NOT NULL
          CHECK (operation IN ('upsert', 'delete')),
        created_at TEXT NOT NULL,
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        UNIQUE(entity_type, sync_id)
      )
    ''');

    // Data lama diberi UUID dan dimasukkan ke antrean
    // untuk persiapan sinkronisasi pertama.
    final sekarang = DateTime.now().toIso8601String();

    for (final tabel in tabelSinkronisasi) {
      final data = await db.query(tabel, columns: ['id'], orderBy: 'id ASC');

      for (final baris in data) {
        final syncId = _uuid.v4();

        await db.update(
          tabel,
          {'sync_id': syncId},
          where: 'id = ?',
          whereArgs: [baris['id']],
        );

        await db.insert('sync_queue', {
          'entity_type': tabel,
          'sync_id': syncId,
          'operation': 'upsert',
          'created_at': sekarang,
        });
      }
    }
  }

  // =========================================================
  // SYNC QUEUE HELPER
  // =========================================================

  Future<void> _catatAntreanSync(
    DatabaseExecutor db, {
    required String entityType,
    required String syncId,
    String operation = 'upsert',
  }) async {
    await db.insert('sync_queue', {
      'entity_type': entityType,
      'sync_id': syncId,
      'operation': operation,
      'created_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // =========================================================
  // MIGRATION VERSION 4
  // =========================================================

  Future<void> _migrasiKategoriFigma(Database db) async {
    final sekarang = DateTime.now().toIso8601String();

    const kategoriBaru = ['Roti & bakery', 'Bumbu dapur'];

    for (final nama in kategoriBaru) {
      final cocok = await db.query(
        'food_categories',
        columns: ['id'],
        where: 'lower(trim(name)) = lower(?)',
        whereArgs: [nama],
        limit: 1,
      );

      if (cocok.isEmpty) {
        await db.insert('food_categories', {
          'name': nama,
          'created_at': sekarang,
        });
      }
    }
  }

  // =========================================================
  // TABLE: FOOD BATCHES
  // =========================================================

  Future<void> _createFoodBatchesTable(Database db) async {
    await db.execute('''
      CREATE TABLE food_batches (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        food_item_id INTEGER NOT NULL,
        quantity REAL NOT NULL DEFAULT 1
          CHECK (quantity >= 0),
        unit TEXT NOT NULL DEFAULT 'pcs',
        purchase_date TEXT NOT NULL,
        expiry_date TEXT,
        price_per_unit REAL
          CHECK (price_per_unit IS NULL OR price_per_unit >= 0),
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_archived INTEGER NOT NULL DEFAULT 0
          CHECK (is_archived IN (0, 1)),
        FOREIGN KEY (food_item_id)
          REFERENCES food_items(id)
          ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_food_batches_item
      ON food_batches(food_item_id)
    ''');

    await db.execute('''
      CREATE INDEX idx_food_batches_expiry
      ON food_batches(expiry_date)
    ''');
  }

  // =========================================================
  // TABLE: FOOD WASTE LOGS
  // =========================================================

  Future<void> _createFoodWasteLogsTable(Database db) async {
    await db.execute('''
      CREATE TABLE food_waste_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        food_item_id INTEGER,
        food_batch_id INTEGER,
        food_name TEXT NOT NULL,
        quantity REAL NOT NULL CHECK (quantity > 0),
        unit TEXT NOT NULL,
        reason TEXT NOT NULL,
        estimated_loss REAL
          CHECK (estimated_loss IS NULL OR estimated_loss >= 0),
        notes TEXT,
        wasted_at TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (food_item_id)
          REFERENCES food_items(id)
          ON DELETE SET NULL,
        FOREIGN KEY (food_batch_id)
          REFERENCES food_batches(id)
          ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_food_waste_logs_date
      ON food_waste_logs(wasted_at)
    ''');

    await db.execute('''
      CREATE INDEX idx_food_waste_logs_item
      ON food_waste_logs(food_item_id)
    ''');
  }

  // =========================================================
  // SEED CATEGORIES
  // =========================================================

  Future<void> _seedCategories(Database db) async {
    final now = DateTime.now().toIso8601String();

    final categories = [
      'Sayur',
      'Buah',
      'Daging dan Ikan',
      'Susu dan Olahan',
      'Makanan Siap Saji',
      'Bahan Pokok',
      'Minuman',
      'Lainnya',
      'Roti & bakery',
      'Bumbu dapur',
    ];

    for (final category in categories) {
      await db.insert('food_categories', {'name': category, 'created_at': now});
    }
  }

  // =========================================================
  // FOOD ITEMS
  // =========================================================

  Future<int> tambahMakanan({
    required String nama,
    required int kategoriId,
    String? catatan,
  }) async {
    final db = await database;
    final sekarang = DateTime.now().toIso8601String();
    final syncId = _uuid.v4();

    return db.transaction((txn) async {
      final foodId = await txn.insert('food_items', {
        'name': nama.trim(),
        'category_id': kategoriId,
        'notes': catatan,
        'created_at': sekarang,
        'updated_at': sekarang,
        'sync_id': syncId,
      });

      await _catatAntreanSync(txn, entityType: 'food_items', syncId: syncId);

      return foodId;
    });
  }

  Future<List<Map<String, dynamic>>> ambilSemuaMakanan() async {
    final db = await database;

    return db.rawQuery('''
      SELECT
        f.id,
        f.name,
        f.notes,
        f.category_id,
        c.name AS category_name,
        COALESCE(SUM(
          CASE
            WHEN b.is_archived = 0 THEN b.quantity
            ELSE 0
          END
        ), 0) AS total_quantity,
        COUNT(
          CASE
            WHEN b.is_archived = 0 THEN b.id
          END
        ) AS total_batches
      FROM food_items f
      LEFT JOIN food_categories c
        ON c.id = f.category_id
      LEFT JOIN food_batches b
        ON b.food_item_id = f.id
      WHERE f.is_archived = 0
      GROUP BY f.id
      ORDER BY f.name COLLATE NOCASE ASC
    ''');
  }

  // =========================================================
  // FOOD BATCHES
  // =========================================================

  Future<int> tambahBatchMakanan({
    required int foodItemId,
    required double jumlah,
    required String satuan,
    required String tanggalPembelian,
    String? tanggalKedaluwarsa,
    double? hargaPerSatuan,
    String? catatan,
  }) async {
    if (jumlah < 0) {
      throw ArgumentError('Jumlah stok tidak boleh negatif.');
    }

    if (hargaPerSatuan != null && hargaPerSatuan < 0) {
      throw ArgumentError('Harga tidak boleh negatif.');
    }

    final db = await database;
    final sekarang = DateTime.now().toIso8601String();
    final syncId = _uuid.v4();

    return db.transaction((txn) async {
      final batchId = await txn.insert('food_batches', {
        'food_item_id': foodItemId,
        'quantity': jumlah,
        'unit': satuan,
        'purchase_date': tanggalPembelian,
        'expiry_date': tanggalKedaluwarsa,
        'price_per_unit': hargaPerSatuan,
        'notes': catatan,
        'created_at': sekarang,
        'updated_at': sekarang,
        'sync_id': syncId,
      });

      await _catatAntreanSync(txn, entityType: 'food_batches', syncId: syncId);

      return batchId;
    });
  }

  // =========================================================
  // USE FOOD
  // =========================================================

  Future<void> gunakanBatch({
    required int foodItemId,
    required int foodBatchId,
    required double jumlah,
    required String satuan,
  }) async {
    if (!jumlah.isFinite || jumlah <= 0) {
      throw ArgumentError('Jumlah yang digunakan harus lebih besar dari nol.');
    }

    final db = await database;
    final sekarang = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final batch = await txn.query(
        'food_batches',
        columns: ['quantity', 'unit', 'sync_id'],
        where: 'id = ? AND food_item_id = ? AND is_archived = 0',
        whereArgs: [foodBatchId, foodItemId],
        limit: 1,
      );

      if (batch.isEmpty) {
        throw StateError('Batch stok tidak ditemukan atau sudah diarsipkan.');
      }

      final stokSaatIni = (batch.first['quantity'] as num).toDouble();
      final satuanBatch = batch.first['unit']?.toString() ?? '';
      final syncId = batch.first['sync_id'] as String?;

      if (syncId == null || syncId.isEmpty) {
        throw StateError('UUID batch tidak ditemukan.');
      }

      if (satuanBatch != satuan) {
        throw StateError('Satuan tidak sesuai dengan batch stok.');
      }

      if (jumlah > stokSaatIni) {
        throw StateError('Jumlah penggunaan melebihi stok tersedia.');
      }

      final jumlahBerubah = await txn.rawUpdate(
        '''
        UPDATE food_batches
        SET quantity = quantity - ?, updated_at = ?
        WHERE id = ?
          AND food_item_id = ?
          AND is_archived = 0
          AND quantity >= ?
        ''',
        [jumlah, sekarang, foodBatchId, foodItemId, jumlah],
      );

      if (jumlahBerubah != 1) {
        throw StateError('Stok berubah atau tidak mencukupi.');
      }

      await _catatAntreanSync(txn, entityType: 'food_batches', syncId: syncId);
    });
  }

  // =========================================================
  // RECORD FOOD WASTE
  // =========================================================

  Future<void> catatSampahMakanan({
    required int foodItemId,
    required int foodBatchId,
    required String namaMakanan,
    required double jumlah,
    required String satuan,
    double? jumlahTercatat,
    String? satuanTercatat,
    required String alasan,
    String? catatan,
  }) async {
    if (!jumlah.isFinite || jumlah <= 0) {
      throw ArgumentError('Jumlah sampah harus lebih besar dari nol.');
    }

    if (alasan.trim().isEmpty) {
      throw ArgumentError('Alasan pembuangan harus diisi.');
    }

    if ((jumlahTercatat == null) != (satuanTercatat == null)) {
      throw ArgumentError('Jumlah dan satuan catatan harus diisi bersama.');
    }
    if (jumlahTercatat != null &&
        (!jumlahTercatat.isFinite || jumlahTercatat <= 0)) {
      throw ArgumentError('Jumlah catatan harus lebih besar dari nol.');
    }
    if (satuanTercatat != null && satuanTercatat.trim().isEmpty) {
      throw ArgumentError('Satuan catatan harus diisi.');
    }

    final db = await database;
    final sekarang = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final batch = await txn.query(
        'food_batches',
        columns: ['quantity', 'unit', 'price_per_unit', 'sync_id'],
        where: '''
          id = ?
          AND food_item_id = ?
          AND is_archived = 0
        ''',
        whereArgs: [foodBatchId, foodItemId],
        limit: 1,
      );

      if (batch.isEmpty) {
        throw StateError('Batch stok tidak ditemukan atau sudah diarsipkan.');
      }

      final stokSaatIni = (batch.first['quantity'] as num).toDouble();
      final satuanBatch = batch.first['unit']?.toString() ?? '';
      final hargaPerSatuan = (batch.first['price_per_unit'] as num?)
          ?.toDouble();
      final batchSyncId = batch.first['sync_id'] as String?;

      if (batchSyncId == null || batchSyncId.isEmpty) {
        throw StateError('UUID batch tidak ditemukan.');
      }

      if (hargaPerSatuan != null &&
          (!hargaPerSatuan.isFinite || hargaPerSatuan < 0)) {
        throw StateError('Harga per satuan batch tidak valid.');
      }

      if (satuanBatch != satuan) {
        throw StateError('Satuan tidak sesuai dengan batch stok.');
      }

      if (jumlah > stokSaatIni) {
        throw StateError('Jumlah sampah melebihi stok yang tersedia.');
      }

      final jumlahBerubah = await txn.rawUpdate(
        '''
        UPDATE food_batches
        SET quantity = quantity - ?,
            updated_at = ?
        WHERE id = ?
          AND food_item_id = ?
          AND is_archived = 0
          AND quantity >= ?
        ''',
        [jumlah, sekarang, foodBatchId, foodItemId, jumlah],
      );

      if (jumlahBerubah != 1) {
        throw StateError('Stok berubah atau tidak mencukupi.');
      }

      // Antrean perubahan jumlah batch.
      await _catatAntreanSync(
        txn,
        entityType: 'food_batches',
        syncId: batchSyncId,
      );

      final estimasiKerugian = hargaPerSatuan == null
          ? null
          : jumlah * hargaPerSatuan;

      // UUID untuk catatan sampah baru.
      final wasteSyncId = _uuid.v4();

      await txn.insert('food_waste_logs', {
        'food_item_id': foodItemId,
        'food_batch_id': foodBatchId,
        'food_name': namaMakanan.trim(),
        'quantity': jumlahTercatat ?? jumlah,
        'unit': satuanTercatat ?? satuan,
        'reason': alasan.trim(),
        'estimated_loss': estimasiKerugian,
        'notes': catatan?.trim().isEmpty == true ? null : catatan?.trim(),
        'wasted_at': sekarang,
        'created_at': sekarang,
        'sync_id': wasteSyncId,
      });

      // Antrean catatan sampah baru.
      await _catatAntreanSync(
        txn,
        entityType: 'food_waste_logs',
        syncId: wasteSyncId,
      );
    });
  }

  // =========================================================
  // FOOD WASTE HISTORY
  // =========================================================

  Future<List<Map<String, dynamic>>> ambilRiwayatSampahMakanan() async {
    final db = await database;

    return db.query(
      'food_waste_logs',
      columns: [
        'id',
        'food_name',
        'quantity',
        'unit',
        'reason',
        'estimated_loss',
        'notes',
        'wasted_at',
      ],
      orderBy: 'wasted_at DESC, id DESC',
    );
  }

  // =========================================================
  // FOOD WASTE STATISTICS
  // =========================================================

  Future<List<Map<String, dynamic>>> ambilCatatanUntukStatistikSampah() async {
    final db = await database;

    return db.query(
      'food_waste_logs',
      columns: ['reason', 'wasted_at', 'created_at', 'estimated_loss'],
      orderBy: 'wasted_at ASC, id ASC',
    );
  }

  Future<Map<String, dynamic>> ambilStatistikSampahMakanan({
    DateTime? dariTanggal,
  }) async {
    final db = await database;

    final List<Object?> argumen = [];
    String filterTanggal = '';

    if (dariTanggal != null) {
      filterTanggal = 'WHERE wasted_at >= ?';
      argumen.add(dariTanggal.toIso8601String());
    }

    final hasil = await db.rawQuery('''
      SELECT
        COUNT(*) AS total_catatan,
        COALESCE(SUM(quantity), 0) AS total_jumlah,
        COUNT(estimated_loss) AS catatan_dengan_harga,
        SUM(estimated_loss) AS total_kerugian
      FROM food_waste_logs
      $filterTanggal
      ''', argumen);

    return hasil.first;
  }

  Future<List<Map<String, dynamic>>> ambilStatistikAlasanSampah({
    DateTime? dariTanggal,
  }) async {
    final db = await database;

    final List<Object?> argumen = [];
    String filterTanggal = '';

    if (dariTanggal != null) {
      filterTanggal = 'WHERE wasted_at >= ?';
      argumen.add(dariTanggal.toIso8601String());
    }

    return db.rawQuery('''
      SELECT
        reason,
        COUNT(*) AS total_catatan,
        COALESCE(SUM(quantity), 0) AS total_jumlah
      FROM food_waste_logs
      $filterTanggal
      GROUP BY reason
      ORDER BY total_catatan DESC, reason ASC
      ''', argumen);
  }
}
