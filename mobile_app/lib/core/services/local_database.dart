import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/api_models.dart';

class LocalDatabase {
  LocalDatabase._();

  static final LocalDatabase instance = LocalDatabase._();
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDB();
    return _db!;
  }

  Future<Database> _initDB() async {
    if (kIsWeb) {
      // In-memory or web fallback handling
      return openDatabase(
        inMemoryDatabasePath,
        version: 1,
        onCreate: _onCreate,
      );
    }
    final String docsPath = (await getApplicationDocumentsDirectory()).path;
    final String dbPath = p.join(docsPath, 'local_history.db');

    return openDatabase(
      dbPath,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE scan_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        filename TEXT NOT NULL,
        prediction TEXT NOT NULL,
        confidence_score REAL NOT NULL,
        confidence_percentage TEXT NOT NULL,
        is_valid_monument INTEGER NOT NULL,
        damage_area_percent REAL,
        regions_found INTEGER,
        disclaimer TEXT,
        thumbnail_b64 TEXT
      )
    ''');
  }

  Future<int> insertScanRecord(ScanHistoryRecord record) async {
    try {
      final Database db = await database;
      return await db.insert('scan_history', <String, Object?>{
        'timestamp': record.timestamp,
        'filename': record.filename,
        'prediction': record.prediction,
        'confidence_score': record.confidenceScore,
        'confidence_percentage': record.confidencePercentage,
        'is_valid_monument': record.isValidMonument ? 1 : 0,
        'damage_area_percent': record.damageAreaPercent,
        'regions_found': record.regionsFound,
        'disclaimer': record.disclaimer,
        'thumbnail_b64': record.thumbnailB64,
      });
    } catch (e) {
      debugPrint('[LocalDatabase] Error inserting record: $e');
      return 0;
    }
  }

  Future<List<ScanHistoryRecord>> getScanRecords({int limit = 50}) async {
    try {
      final Database db = await database;
      final List<Map<String, Object?>> maps = await db.query(
        'scan_history',
        orderBy: 'id DESC',
        limit: limit,
      );

      return maps.map<ScanHistoryRecord>((Map<String, Object?> m) {
        return ScanHistoryRecord(
          id: (m['id'] as num).toInt(),
          timestamp: m['timestamp'] as String,
          filename: m['filename'] as String,
          prediction: m['prediction'] as String,
          confidenceScore: (m['confidence_score'] as num).toDouble(),
          confidencePercentage: m['confidence_percentage'] as String,
          isValidMonument: (m['is_valid_monument'] as num) == 1,
          damageAreaPercent: (m['damage_area_percent'] as num?)?.toDouble(),
          regionsFound: (m['regions_found'] as num?)?.toInt(),
          disclaimer: m['disclaimer'] as String?,
          thumbnailB64: m['thumbnail_b64'] as String?,
        );
      }).toList();
    } catch (e) {
      debugPrint('[LocalDatabase] Error fetching records: $e');
      return <ScanHistoryRecord>[];
    }
  }

  Future<int> clearScanHistory() async {
    try {
      final Database db = await database;
      return await db.delete('scan_history');
    } catch (e) {
      debugPrint('[LocalDatabase] Error clearing records: $e');
      return 0;
    }
  }
}
