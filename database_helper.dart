import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  // Singleton pattern
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  // Get database instance
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  // Initialize database
  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'currency_converter.db');

    // Open the database and create tables if not exist
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE history(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            conversion TEXT NOT NULL,
            timestamp TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE rates(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            code TEXT NOT NULL UNIQUE,
            rate REAL NOT NULL
          )
        ''');
      },
    );
  }

  // ================================
  // 🔹 HISTORY TABLE METHODS
  // ================================

  // Insert a conversion history record
  Future<int> insertHistory(String conversion) async {
    final db = await database;
    return await db.insert('history', {
      'conversion': conversion,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  // Get all conversion history (latest first)
  Future<List<Map<String, dynamic>>> getHistory() async {
    final db = await database;
    return await db.query('history', orderBy: 'id DESC');
  }

  // Delete one history record
  Future<int> deleteHistory(int id) async {
    final db = await database;
    return await db.delete('history', where: 'id = ?', whereArgs: [id]);
  }

  // Clear all history records
  Future<int> clearHistory() async {
    final db = await database;
    return await db.delete('history');
  }

  // ================================
  // 🔹 RATES TABLE METHODS
  // ================================

  // Insert or update a custom currency rate
  Future<void> insertOrUpdateRate(String code, double rate) async {
    final db = await database;
    await db.insert(
      'rates',
      {'code': code, 'rate': rate},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Get all custom rates
  Future<Map<String, double>> getExtraRates() async {
    final db = await database;
    final result = await db.query('rates');

    return {
      for (var row in result) row['code'] as String: row['rate'] as double,
    };
  }

  // Delete a specific currency rate
  Future<int> deleteRate(String code) async {
    final db = await database;
    return await db.delete('rates', where: 'code = ?', whereArgs: [code]);
  }

  // Clear all custom rates
  Future<int> clearRates() async {
    final db = await database;
    return await db.delete('rates');
  }
}
