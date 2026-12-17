import 'dart:convert';
import 'package:sqflite/sqflite.dart';

typedef Draft = Map<String, dynamic>;

class Projects {
  static Future<Database> open() => openDatabase('field_projects.db',
      version: 1,
      onCreate: (db, _) => db.execute(
          'CREATE TABLE entries (id INTEGER PRIMARY KEY, project TEXT NOT NULL, payload TEXT NOT NULL)'));
  static Future<List<Draft>> list() async {
    final rows = await (await open())
        .query('entries', orderBy: 'project COLLATE NOCASE, id DESC');
    return [
      for (final r in rows)
        {
          ...jsonDecode(r['payload'] as String) as Draft,
          'id': r['id'],
          'project': r['project']
        }
    ];
  }

  static Future<void> save(String project, Draft draft) async {
    await (await open()).insert(
        'entries', {'project': project.trim(), 'payload': jsonEncode(draft)});
  }

  static Future<void> change(int id, Draft data) async {
    final copy = Map<String, dynamic>.of(data)
      ..remove('id')
      ..remove('project');
    final count = await (await open()).update(
        'entries', {'payload': jsonEncode(copy)},
        where: 'id = ?', whereArgs: [id]);
    if (count != 1) throw StateError('No matching entry');
  }

  static Future<void> remove(int id) async {
    await (await _details()).transaction((txn) async {
      await txn.delete('entries', where: 'id = ?', whereArgs: [id]);
      await _clean(txn);
    });
  }

  static Future<void> saveRoom(
      String project, Draft snapshot, List<Draft> lines,
      {int? id}) async {
    await (await open()).transaction((db) async {
      final base = {'project': project, 'payload': jsonEncode(snapshot)};
      final room = id ?? await db.insert('entries', base);
      final previous = <String, Draft>{};
      if (id != null) {
        final updated = await db.update('entries', base,
            where: 'project=? AND id=?', whereArgs: [project, id]);
        if (updated != 1) throw StateError('Missing room');
        for (final row in await db
            .query('entries', where: 'project=?', whereArgs: [project])) {
          final payload = jsonDecode(row['payload'] as String) as Draft;
          if (payload['roomId'] == id) {
            previous[payload['part']] = payload;
            await db.delete('entries', where: 'id=?', whereArgs: [row['id']]);
          }
        }
      }
      for (final item in lines) {
        final last = previous[item['part']];
        final same = last != null &&
            last['title'] == item['title'] &&
            last['amount'] == item['amount'];
        await db.insert('entries', {
          'project': project,
          'payload': jsonEncode(
              {...item, 'roomId': room, 'done': same && last['done'] == true})
        });
      }
    });
  }

  static Future<void> _clean(Transaction txn) => txn.execute(
      'DELETE FROM estimate_details WHERE project NOT IN (SELECT DISTINCT project FROM entries)');
  static Future<void> deleteRoom(String project, int id) async {
    await (await _details()).transaction((db) async {
      for (final row in await db
          .query('entries', where: 'project=?', whereArgs: [project])) {
        final payload = jsonDecode(row['payload'] as String) as Draft;
        if (row['id'] == id || payload['roomId'] == id) {
          await db.delete('entries', where: 'id=?', whereArgs: [row['id']]);
        }
      }
      await _clean(db);
    });
  }

  static Future<Database> _details() async {
    final db = await open();
    await db.execute(
        'CREATE TABLE IF NOT EXISTS estimate_details (project TEXT PRIMARY KEY, data TEXT NOT NULL)');
    return db;
  }

  static Future<Draft> details(String project) async {
    final rows = await (await _details())
        .query('estimate_details', where: 'project=?', whereArgs: [project]);
    return rows.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(rows.first['data'] as String) as Draft;
  }

  static Future<void> putDetails(String project, Draft data) async {
    await (await _details()).insert(
        'estimate_details', {'project': project, 'data': jsonEncode(data)},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
