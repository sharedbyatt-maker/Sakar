import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class HistoryItem {
  final int? id;
  final String sourceLang;
  final String targetLang;
  final String sourceText;
  final String translatedText;
  final bool isFavorite;
  final int createdAt;

  const HistoryItem({
    this.id,
    required this.sourceLang,
    required this.targetLang,
    required this.sourceText,
    required this.translatedText,
    this.isFavorite = false,
    required this.createdAt,
  });

  factory HistoryItem.fromMap(Map<String, Object?> map) {
    return HistoryItem(
      id: map['id'] as int?,
      sourceLang: map['source_lang'] as String,
      targetLang: map['target_lang'] as String,
      sourceText: map['source_text'] as String,
      translatedText: map['translated_text'] as String,
      isFavorite: (map['is_favorite'] as int? ?? 0) == 1,
      createdAt: map['created_at'] as int,
    );
  }
}

/// Local SQLite database for LRU translation cache (2000 entries) and history (200 entries).
class LocalDb {
  static const int _maxCacheEntries = 2000;
  static const int _maxHistoryEntries = 200;

  Database? _db;

  Future<Database> _open() async {
    if (_db != null) return _db!;
    final dbPath = p.join(await getDatabasesPath(), 'sakar.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE translation_cache (
            cache_key TEXT PRIMARY KEY,
            translated TEXT NOT NULL,
            last_used INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            source_lang TEXT NOT NULL,
            target_lang TEXT NOT NULL,
            source_text TEXT NOT NULL,
            translated_text TEXT NOT NULL,
            is_favorite INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  String _makeKey(String from, String to, String text) {
    return '$from|$to|${text.trim()}';
  }

  Future<String?> getCached(String from, String to, String text) async {
    final db = await _open();
    final key = _makeKey(from, to, text);
    final rows = await db.query(
      'translation_cache',
      columns: ['translated'],
      where: 'cache_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    await db.update(
      'translation_cache',
      {'last_used': DateTime.now().millisecondsSinceEpoch},
      where: 'cache_key = ?',
      whereArgs: [key],
    );
    return rows.first['translated'] as String;
  }

  Future<void> putCached(
    String from,
    String to,
    String text,
    String translated,
  ) async {
    final db = await _open();
    final key = _makeKey(from, to, text);
    await db.insert(
      'translation_cache',
      {
        'cache_key': key,
        'translated': translated,
        'last_used': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.rawDelete('''
      DELETE FROM translation_cache
      WHERE cache_key NOT IN (
        SELECT cache_key FROM translation_cache
        ORDER BY last_used DESC
        LIMIT $_maxCacheEntries
      )
    ''');
  }

  Future<int> getCacheCount() async {
    final db = await _open();
    final rows = await db.rawQuery('SELECT COUNT(*) AS cnt FROM translation_cache');
    return (rows.first['cnt'] as int?) ?? 0;
  }

  Future<void> clearCache() async {
    final db = await _open();
    await db.delete('translation_cache');
  }

  Future<void> addHistory(HistoryItem item) async {
    final db = await _open();
    await db.insert('history', {
      'source_lang': item.sourceLang,
      'target_lang': item.targetLang,
      'source_text': item.sourceText,
      'translated_text': item.translatedText,
      'is_favorite': item.isFavorite ? 1 : 0,
      'created_at': item.createdAt,
    });
    await db.rawDelete('''
      DELETE FROM history
      WHERE is_favorite = 0 AND id NOT IN (
        SELECT id FROM history
        ORDER BY created_at DESC
        LIMIT $_maxHistoryEntries
      )
    ''');
  }

  Future<List<HistoryItem>> getHistory({
    String query = '',
    bool favoritesOnly = false,
    int limit = _maxHistoryEntries,
    int offset = 0,
  }) async {
    final db = await _open();
    final q = query.trim();
    final clauses = [
      if (favoritesOnly) 'is_favorite = 1',
      if (q.isNotEmpty) '(source_text LIKE ? OR translated_text LIKE ?)',
    ];
    final rows = await db.query('history',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: q.isEmpty ? null : ['%$q%', '%$q%'],
      orderBy: 'created_at DESC, id DESC',
      limit: limit, offset: offset);
    return rows.map(HistoryItem.fromMap).toList();
  }

  Future<void> toggleFavorite(int id, bool nextValue) async {
    final db = await _open();
    await db.update(
      'history',
      {'is_favorite': nextValue ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteHistory(int id) async {
    final db = await _open();
    await db.delete('history', where: 'id = ?', whereArgs: [id]);
  }
}
