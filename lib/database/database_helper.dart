
  import 'package:path/path.dart' as p;
  import 'package:sqflite/sqflite.dart';

  class DatabaseHelper {
    DatabaseHelper._();

    static final DatabaseHelper instance = DatabaseHelper._();

    static const int _version = 3;
    static const String _databaseName = 'foodwise.db';

    Database? _database;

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
  }

    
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
    }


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
      ];

      for (final category in categories) {
        await db.insert('food_categories', {
          'name': category,
          'created_at': now,
        });
      }
    }
    
    Future<int> tambahMakanan({
      required String nama,
      required int kategoriId,
      String? catatan,
    }) async {
      final db = await database;
      final sekarang = DateTime.now().toIso8601String();

      return db.insert('food_items', {
        'name': nama.trim(),
        'category_id': kategoriId,
        'notes': catatan,
        'created_at': sekarang,
        'updated_at': sekarang,
      });
    }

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

      return db.insert('food_batches', {
        'food_item_id': foodItemId,
        'quantity': jumlah,
        'unit': satuan,
        'purchase_date': tanggalPembelian,
        'expiry_date': tanggalKedaluwarsa,
        'price_per_unit': hargaPerSatuan,
        'notes': catatan,
        'created_at': sekarang,
        'updated_at': sekarang,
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
    
  Future<void> catatSampahMakanan({
    required int foodItemId,
    required int foodBatchId,
    required String namaMakanan,
    required double jumlah,
    required String satuan,
    required String alasan,
    required double? hargaPerSatuan,
    String? catatan,
  }) async {
    if (!jumlah.isFinite || jumlah <= 0) {
      throw ArgumentError('Jumlah sampah harus lebih besar dari nol.');
    }

    if (hargaPerSatuan != null &&
        (!hargaPerSatuan.isFinite || hargaPerSatuan < 0)) {
      throw ArgumentError('Harga per satuan tidak valid.');
    }

    if (alasan.trim().isEmpty) {
      throw ArgumentError('Alasan pembuangan harus diisi.');
    }

    final db = await database;
    final sekarang = DateTime.now().toIso8601String();
    final estimasiKerugian = hargaPerSatuan == null
        ? null
        : jumlah * hargaPerSatuan;

    await db.transaction((txn) async {
      final batch = await txn.query(
        'food_batches',
        columns: ['quantity', 'unit'],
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
        [
          jumlah,
          sekarang,
          foodBatchId,
          foodItemId,
          jumlah,
        ],
      );

      if (jumlahBerubah != 1) {
        throw StateError('Stok berubah atau tidak mencukupi.');
      }

      await txn.insert('food_waste_logs', {
        'food_item_id': foodItemId,
        'food_batch_id': foodBatchId,
        'food_name': namaMakanan.trim(),
        'quantity': jumlah,
        'unit': satuan,
        'reason': alasan.trim(),
        'estimated_loss': estimasiKerugian,
        'notes': catatan?.trim().isEmpty == true ? null : catatan?.trim(),
        'wasted_at': sekarang,
        'created_at': sekarang,
      });
    });
  }
  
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
        COALESCE(SUM(estimated_loss), 0) AS total_kerugian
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
