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

  static Future<void> remove(int id) async {
    await (await open()).delete('entries', where: 'id = ?', whereArgs: [id]);
  }
}
