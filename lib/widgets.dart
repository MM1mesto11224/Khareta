import 'package:flutter/material.dart';

const palette = [Colors.teal, Colors.indigo, Colors.orange, Colors.purple, Colors.green, Colors.red, Colors.brown];

/// سمات ألوان الفروع (كلها 7 ألوان)
const themes = <List<Color>>[
  [Colors.teal, Colors.indigo, Colors.orange, Colors.purple, Colors.green, Colors.red, Colors.brown],
  [Color(0xFF1E88E5), Color(0xFF43A047), Color(0xFFFDD835), Color(0xFFE53935), Color(0xFF8E24AA), Color(0xFF00ACC1), Color(0xFFF4511E)],
  [Color(0xFF455A64), Color(0xFF6D4C41), Color(0xFF546E7A), Color(0xFF78909C), Color(0xFF5D4037), Color(0xFF37474F), Color(0xFF8D6E63)],
  [Color(0xFFEC407A), Color(0xFFAB47BC), Color(0xFF7E57C2), Color(0xFF5C6BC0), Color(0xFF26A69A), Color(0xFFFFA726), Color(0xFFEF5350)],
];
const marks = ['⭐', '❗', '❓', '✅', '❌', '💡', '📌', '🔥'];

Future<String?> askText(BuildContext context, String title, String initial) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (_) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, maxLines: null),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, c.text), child: const Text('حفظ')),
        ],
      ),
    ),
  );
}
