import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'model.dart';

class ArchiveItem {
  final String id, name;
  final int ts;
  final N node;
  ArchiveItem(this.id, this.name, this.ts, this.node);
}

/// حفظ محلي: الخريطة الحالية + أرشيف خرائط مسمّاة
class Store {
  static const _cur = 'khareeta:current:v1';
  static const _arc = 'khareeta:archive:v1';

  static Future<void> saveCurrent(N root) async {
    try {
      (await SharedPreferences.getInstance()).setString(_cur, jsonEncode(root.toJson()));
    } catch (_) {}
  }

  static Future<N?> loadCurrent() async {
    try {
      final s = (await SharedPreferences.getInstance()).getString(_cur);
      return s == null ? null : N.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> _all() async {
    final s = (await SharedPreferences.getInstance()).getString(_arc);
    return s == null ? {} : jsonDecode(s) as Map<String, dynamic>;
  }

  static Future<String> saveToArchive(String? id, String name, N root) async {
    final all = await _all();
    final key = id ?? DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    all[key] = {'name': name, 'ts': DateTime.now().millisecondsSinceEpoch, 'data': root.toJson()};
    await (await SharedPreferences.getInstance()).setString(_arc, jsonEncode(all));
    return key;
  }

  static Future<List<ArchiveItem>> list() async {
    final all = await _all();
    final items = [
      for (final e in all.entries)
        ArchiveItem(e.key, e.value['name'] as String, e.value['ts'] as int,
            N.fromJson(e.value['data'] as Map<String, dynamic>))
    ]..sort((a, b) => b.ts.compareTo(a.ts));
    return items;
  }

  static Future<void> remove(String id) async {
    final all = await _all()..remove(id);
    await (await SharedPreferences.getInstance()).setString(_arc, jsonEncode(all));
  }
}
