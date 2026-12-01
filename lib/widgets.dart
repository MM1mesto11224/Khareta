import 'package:flutter/material.dart';

const palette = [Colors.teal, Colors.indigo, Colors.orange, Colors.purple, Colors.green, Colors.red, Colors.brown];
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
