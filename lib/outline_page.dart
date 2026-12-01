import 'package:flutter/material.dart';
import 'model.dart';
import 'widgets.dart';

/// وضع المخطط: نفس الخريطة كقائمة هرمية للكتابة السريعة
class OutlinePage extends StatefulWidget {
  final N root;
  final void Function(VoidCallback) commit;
  const OutlinePage({super.key, required this.root, required this.commit});
  @override
  State<OutlinePage> createState() => _OutlinePageState();
}

class _OutlinePageState extends State<OutlinePage> {
  void _do(VoidCallback f) {
    widget.commit(f);
    setState(() {});
  }

  List<Widget> _rows(N n, int d) {
    final rows = <Widget>[
      ListTile(
        dense: true,
        contentPadding: EdgeInsetsDirectional.only(start: 8 + d * 22.0, end: 4),
        leading: n.kids.isEmpty
            ? const SizedBox(width: 24)
            : IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(n.collapsed ? Icons.chevron_left : Icons.expand_more),
                onPressed: () => _do(() => n.collapsed = !n.collapsed),
              ),
        title: Text('${n.mark} ${n.text}'.trim(), style: TextStyle(fontWeight: d <= 1 ? FontWeight.bold : FontWeight.normal)),
        onTap: () async {
          final t = await askText(context, 'تعديل النص', n.text);
          if (t != null && t.trim().isNotEmpty) _do(() => n.text = t.trim());
        },
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            tooltip: 'إضافة فرع',
            icon: const Icon(Icons.add),
            onPressed: () async {
              final t = await askText(context, 'عقدة فرعية جديدة', '');
              if (t != null && t.trim().isNotEmpty) {
                _do(() {
                  n.kids.add(N(t.trim()));
                  n.collapsed = false;
                });
              }
            },
          ),
          if (n != widget.root)
            IconButton(
              tooltip: 'حذف',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _do(() => widget.root.parentOf(n)?.kids.remove(n)),
            ),
        ]),
      ),
    ];
    if (!n.collapsed) {
      for (final k in n.kids) {
        rows.addAll(_rows(k, d + 1));
      }
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('وضع المخطط')),
          body: ListView(children: _rows(widget.root, 0)),
        ),
      );
}
