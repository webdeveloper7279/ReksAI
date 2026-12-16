import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Faqat nom, sana va natija saqlanadi - asl media saqlanmaydi.
class HistoryItem {
  HistoryItem({required this.kind, required this.name, required this.result, required this.date, this.score});
  final String kind; // image | video | audio | live_video | live_audio | message
  final String name;
  final String result;
  final DateTime date;
  final double? score;

  Map<String, dynamic> toJson() =>
      {'kind': kind, 'name': name, 'result': result, 'date': date.toIso8601String(), 'score': score};

  factory HistoryItem.fromJson(Map<String, dynamic> j) => HistoryItem(
        kind: j['kind'] as String,
        name: j['name'] as String,
        result: j['result'] as String,
        date: DateTime.parse(j['date'] as String),
        score: (j['score'] as num?)?.toDouble(),
      );
}

abstract final class History {
  static const _key = 'reks_history';
  static const limit = 20;

  static Future<List<HistoryItem>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final items = <HistoryItem>[];
    for (final raw in prefs.getStringList(_key) ?? const <String>[]) {
      try {
        items.add(HistoryItem.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {
        // Buzilgan yozuv o'tkazib yuboriladi.
      }
    }
    return items;
  }

  static Future<void> add(HistoryItem item) async {
    final prefs = await SharedPreferences.getInstance();
    final list = [jsonEncode(item.toJson()), ...?prefs.getStringList(_key)];
    await prefs.setStringList(_key, list.take(limit).toList());
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
