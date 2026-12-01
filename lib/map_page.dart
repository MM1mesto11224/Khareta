import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'credit_bar.dart';
import 'export_docx.dart';
import 'export_pdf.dart';
import 'model.dart';
import 'outline_page.dart';
import 'store.dart';
import 'widgets.dart';

const double _w = 150, _h = 44, _gx = 60, _gy = 16, _gv = 50;

class MapPage extends StatefulWidget {
  const MapPage({super.key});
  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  N root = N('الفكرة الرئيسية');
  N? sel;
  final List<String> undo = [], redo = [];
  String? mapId;
  String mapName = 'خريطة بلا عنوان';
  bool vertical = false;
  final _tc = TransformationController();
  final _mapKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    Store.loadCurrent().then((n) {
      if (n != null && mounted) setState(() => root = n);
    });
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  void _msg(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  // ---------- الحالة والتراجع ----------
  void _commit(VoidCallback change) {
    undo.add(jsonEncode(root.toJson()));
    if (undo.length > 100) undo.removeAt(0);
    redo.clear();
    setState(change);
    Store.saveCurrent(root);
  }

  void _restore(List<String> from, List<String> to) {
    if (from.isEmpty) return;
    to.add(jsonEncode(root.toJson()));
    setState(() {
      root = N.fromJson(jsonDecode(from.removeLast()) as Map<String, dynamic>);
      sel = null;
    });
    Store.saveCurrent(root);
  }

  void _load(N n, {String? id, String name = 'خريطة بلا عنوان'}) {
    setState(() {
      root = n;
      sel = null;
      mapId = id;
      mapName = name;
      undo.clear();
      redo.clear();
    });
    Store.saveCurrent(root);
  }

  // ---------- عمليات العقد ----------
  Future<void> _edit() async {
    final n = sel;
    if (n == null) return;
    final t = await askText(context, 'تعديل النص', n.text);
    if (t != null && t.trim().isNotEmpty) _commit(() => n.text = t.trim());
  }

  Future<void> _add({bool sibling = false}) async {
    final cur = sel ?? root;
    final parent = sibling ? root.parentOf(cur) : cur;
    if (parent == null) return _msg('العقدة الرئيسية ليس لها شقيق');
    final t = await askText(context, sibling ? 'عقدة شقيقة جديدة' : 'عقدة فرعية جديدة', '');
    if (t == null || t.trim().isEmpty) return;
    final n = N(t.trim());
    _commit(() {
      if (sibling) {
        parent.kids.insert(parent.kids.indexOf(cur) + 1, n);
      } else {
        parent.kids.add(n);
      }
      parent.collapsed = false;
      sel = n;
    });
  }

  void _delete() {
    final n = sel;
    final p = n == null ? null : root.parentOf(n);
    if (p == null) return;
    _commit(() {
      p.kids.remove(n);
      sel = null;
    });
  }

  void _shift(int dir) {
    final n = sel;
    final p = n == null ? null : root.parentOf(n);
    if (p == null) return;
    final i = p.kids.indexOf(n!), j = i + dir;
    if (j < 0 || j >= p.kids.length) return;
    _commit(() {
      p.kids[i] = p.kids[j];
      p.kids[j] = n;
    });
  }

  void _move(N a, N target) {
    final p = root.parentOf(a);
    if (p == null) return;
    _commit(() {
      p.kids.remove(a);
      target.kids.add(a);
      target.collapsed = false;
      sel = a;
    });
  }

  void _sheet(Widget child) => showModalBottomSheet<void>(
        context: context,
        builder: (_) => Directionality(textDirection: TextDirection.rtl, child: Padding(padding: const EdgeInsets.all(16), child: child)),
      );

  void _pickColor() {
    final n = sel;
    if (n == null) return;
    _sheet(Wrap(spacing: 12, runSpacing: 12, children: [
      ActionChip(label: const Text('تلقائي'), onPressed: () { Navigator.pop(context); _commit(() => n.color = -1); }),
      for (var i = 0; i < palette.length; i++)
        GestureDetector(
          onTap: () { Navigator.pop(context); _commit(() => n.color = i); },
          child: CircleAvatar(backgroundColor: palette[i], radius: 18),
        ),
    ]));
  }

  void _pickMark() {
    final n = sel;
    if (n == null) return;
    _sheet(Wrap(spacing: 12, runSpacing: 12, children: [
      ActionChip(label: const Text('بدون'), onPressed: () { Navigator.pop(context); _commit(() => n.mark = ''); }),
      for (final m in marks)
        GestureDetector(
          onTap: () { Navigator.pop(context); _commit(() => n.mark = m); },
          child: Text(m, style: const TextStyle(fontSize: 30)),
        ),
    ]));
  }

  // ---------- الأرشيف والتصدير ----------
  Future<void> _saveToArchive() async {
    final name = await askText(context, 'اسم الخريطة', mapName);
    if (name == null || name.trim().isEmpty) return;
    mapName = name.trim();
    mapId = await Store.saveToArchive(mapId, mapName, root);
    _msg('تم الحفظ في الأرشيف');
  }

  Future<({Uint8List png, int w, int h})?> _capture() async {
    setState(() => sel = null);
    await WidgetsBinding.instance.endOfFrame;
    final ro = _mapKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (ro == null) return null;
    final ratio = (3000 / ro.size.width).clamp(1.0, 3.0);
    final img = await ro.toImage(pixelRatio: ratio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return null;
    return (png: data.buffer.asUint8List(), w: img.width, h: img.height);
  }

  Future<void> _save(String name, Uint8List bytes) async {
    final path = await FilePicker.platform.saveFile(dialogTitle: 'حفظ الملف', fileName: name, bytes: bytes);
    _msg(path == null ? 'أُلغي الحفظ' : 'تم حفظ الملف');
  }

  Future<void> _export(String kind) async {
    try {
      final c = await _capture();
      if (c == null) return _msg('تعذّر التقاط الخريطة');
      if (kind == 'png') {
        await _save('$mapName.png', c.png);
      } else if (kind == 'pdf') {
        await _save('$mapName.pdf', await buildPdf(c.png, c.w, c.h));
      } else {
        await _save('$mapName.docx', buildDocx(mapName, root, png: c.png, w: c.w, h: c.h));
      }
    } catch (e) {
      _msg('فشل التصدير: $e');
    }
  }

  Future<void> _import() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    try {
      final n = N.fromJson(jsonDecode(data?.text ?? '') as Map<String, dynamic>);
      _commit(() {
        root = n;
        sel = null;
      });
    } catch (_) {
      _msg('لا يوجد محتوى صالح في الحافظة');
    }
  }

  Future<void> _menu(String v) async {
    switch (v) {
      case 'png':
      case 'pdf':
      case 'docx':
        await _export(v);
      case 'outline':
        await Clipboard.setData(ClipboardData(text: outlineText(root)));
        _msg('تم نسخ المخطط النصي');
      case 'copy':
        await Clipboard.setData(ClipboardData(text: jsonEncode(root.toJson())));
        _msg('تم نسخ الخريطة (JSON)');
      case 'paste':
        await _import();
      case 'layout':
        setState(() => vertical = !vertical);
      case 'reset':
        _tc.value = Matrix4.identity();
    }
  }

  // ---------- التخطيط ----------
  double _place(N n, int d, double start, Map<N, Rect> out) {
    final kids = n.collapsed ? const <N>[] : n.kids;
    final size = vertical ? _w : _h;
    Rect at(double b) => vertical ? Rect.fromLTWH(b, d * (_h + _gv), _w, _h) : Rect.fromLTWH(d * (_w + _gx), b, _w, _h);
    if (kids.isEmpty) {
      out[n] = at(start);
      return size + _gy;
    }
    double y = start, total = 0;
    for (final k in kids) {
      final u = _place(k, d + 1, y, out);
      y += u;
      total += u;
    }
    out[n] = at(start + (total - _gy) / 2 - size / 2);
    return total;
  }

  Widget _nodeWidget(N n, Rect r, int depth) {
    final color = palette[(n.color >= 0 ? n.color : depth) % palette.length];
    Widget box(bool selected) => _NodeBox(
          n: n,
          color: color,
          selected: selected,
          onTap: () => setState(() => sel = n),
          onEdit: () {
            sel = n;
            _edit();
          },
          onToggle: () => _commit(() => n.collapsed = !n.collapsed),
        );
    return Positioned(
      left: r.left,
      top: r.top,
      width: _w,
      height: _h,
      child: DragTarget<N>(
        onWillAcceptWithDetails: (d) => !d.data.contains(n),
        onAcceptWithDetails: (d) => _move(d.data, n),
        builder: (_, cand, __) => LongPressDraggable<N>(
          data: n,
          maxSimultaneousDrags: n == root ? 0 : 1,
          feedback: Material(color: Colors.transparent, child: SizedBox(width: _w, height: _h, child: box(false))),
          childWhenDragging: Opacity(opacity: 0.3, child: box(false)),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: cand.isNotEmpty ? Border.all(color: Colors.red, width: 3) : null,
            ),
            child: box(sel == n),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pos = <N, Rect>{};
    _place(root, 0, 20, pos);
    final maxR = pos.values.map((r) => r.right).reduce(math.max);
    final maxB = pos.values.map((r) => r.bottom).reduce(math.max);
    final rects = {
      for (final e in pos.entries)
        e.key: vertical ? e.value.shift(const Offset(0, 20)) : Rect.fromLTWH(maxR + 20 - e.value.right, e.value.top, _w, _h)
    };
    final canvas = Size(maxR + (vertical ? 20 : 40), maxB + (vertical ? 40 : 20));
    final depth = <N, int>{};
    void walk(N n, int d) {
      depth[n] = d;
      for (final k in n.kids) {
        walk(k, d + 1);
      }
    }
    walk(root, 0);

    final body = InteractiveViewer(
      transformationController: _tc,
      constrained: false,
      minScale: 0.3,
      maxScale: 3,
      boundaryMargin: const EdgeInsets.all(400),
      child: RepaintBoundary(
        key: _mapKey,
        child: Container(
          color: Colors.white,
          width: canvas.width,
          height: canvas.height,
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _Lines(root, rects, vertical))),
            for (final e in rects.entries) _nodeWidget(e.key, e.value, depth[e.key]!),
          ]),
        ),
      ),
    );

    return Scaffold(
      drawer: _drawer(),
      appBar: AppBar(
        title: Text(mapName == 'خريطة بلا عنوان' ? 'مصمم خارطة المفاهيم' : mapName),
        actions: [
          IconButton(tooltip: 'تراجع', onPressed: undo.isEmpty ? null : () => _restore(undo, redo), icon: const Icon(Icons.undo)),
          IconButton(tooltip: 'إعادة', onPressed: redo.isEmpty ? null : () => _restore(redo, undo), icon: const Icon(Icons.redo)),
          IconButton(
            tooltip: 'وضع المخطط',
            icon: const Icon(Icons.format_list_bulleted),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => OutlinePage(root: root, commit: _commit)))
                .then((_) => setState(() {})),
          ),
          PopupMenuButton<String>(
            tooltip: 'المزيد',
            onSelected: _menu,
            itemBuilder: (_) => [
              PopupMenuItem(value: 'layout', child: Text(vertical ? 'عرض أفقي (خريطة)' : 'عرض عمودي (هيكل)')),
              const PopupMenuItem(value: 'reset', child: Text('إعادة ضبط العرض')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'png', child: Text('تصدير كصورة (PNG)')),
              const PopupMenuItem(value: 'pdf', child: Text('تصدير PDF')),
              const PopupMenuItem(value: 'docx', child: Text('تصدير Word (صورة + مخطط)')),
              const PopupMenuItem(value: 'outline', child: Text('نسخ كمخطط نصي')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'copy', child: Text('نسخ الخريطة كـ JSON')),
              const PopupMenuItem(value: 'paste', child: Text('استيراد من الحافظة')),
            ],
          ),
        ],
      ),
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.tab): () => _add(),
          const SingleActivator(LogicalKeyboardKey.enter): () => _add(sibling: true),
          const SingleActivator(LogicalKeyboardKey.delete): _delete,
          const SingleActivator(LogicalKeyboardKey.f2): _edit,
          const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () => _restore(undo, redo),
          const SingleActivator(LogicalKeyboardKey.keyY, control: true): () => _restore(redo, undo),
          const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () => _restore(undo, redo),
          const SingleActivator(LogicalKeyboardKey.keyY, meta: true): () => _restore(redo, undo),
        },
        child: Focus(autofocus: true, child: body),
      ),
      bottomNavigationBar: Material(
        elevation: 8,
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CreditBar(),
            SizedBox(
            height: 62,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              _Act(Icons.subdirectory_arrow_left, 'فرع', _add),
              _Act(Icons.call_split, 'شقيق', sel == null ? null : () => _add(sibling: true)),
              _Act(Icons.edit, 'تعديل', sel == null ? null : _edit),
              _Act(Icons.palette_outlined, 'لون', sel == null ? null : _pickColor),
              _Act(Icons.emoji_objects_outlined, 'علامة', sel == null ? null : _pickMark),
              _Act(Icons.arrow_upward, 'أعلى', sel == null ? null : () => _shift(-1)),
              _Act(Icons.arrow_downward, 'أسفل', sel == null ? null : () => _shift(1)),
              _Act(Icons.delete_outline, 'حذف', sel == null || sel == root ? null : _delete),
            ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _drawer() => Drawer(
        child: SafeArea(
          child: ListView(children: [
            const ListTile(title: Text('القائمة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
            ListTile(
                leading: const Icon(Icons.note_add_outlined),
                title: const Text('خريطة جديدة'),
                onTap: () { Navigator.pop(context); _load(N('الفكرة الرئيسية')); }),
            ListTile(
                leading: const Icon(Icons.save_outlined),
                title: const Text('حفظ في الأرشيف'),
                onTap: () { Navigator.pop(context); _saveToArchive(); }),
            ExpansionTile(
              leading: const Icon(Icons.dashboard_customize_outlined),
              title: const Text('القوالب'),
              children: [
                for (final t in templates.entries)
                  ListTile(
                      contentPadding: const EdgeInsetsDirectional.only(start: 56, end: 16),
                      title: Text(t.key),
                      onTap: () { Navigator.pop(context); _load(t.value(), name: t.key); }),
              ],
            ),
            ExpansionTile(
              leading: const Icon(Icons.folder_open),
              title: const Text('الأرشيف'),
              children: [
                FutureBuilder<List<ArchiveItem>>(
                  future: Store.list(),
                  builder: (_, snap) {
                    final items = snap.data ?? [];
                    if (items.isEmpty) return const ListTile(title: Text('لا توجد خرائط محفوظة'));
                    return Column(children: [
                      for (final it in items)
                        ListTile(
                          contentPadding: const EdgeInsetsDirectional.only(start: 56, end: 8),
                          title: Text(it.name),
                          onTap: () { Navigator.pop(context); _load(it.node, id: it.id, name: it.name); },
                          trailing: IconButton(
                            tooltip: 'حذف',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async { await Store.remove(it.id); if (mounted) setState(() {}); },
                          ),
                        ),
                    ]);
                  },
                ),
              ],
            ),
            const Divider(),
            const ListTile(
              leading: Icon(Icons.keyboard_outlined),
              title: Text('اختصارات (حاسوب)'),
              subtitle: Text('Tab فرع · Enter شقيق · F2 تعديل · Delete حذف · Ctrl+Z/Y'),
            ),
            const ListTile(leading: Icon(Icons.info_outline), title: Text('مجاني ومفتوح المصدر (MIT)')),
            ListTile(
              leading: const Icon(Icons.favorite_border),
              title: const Text('من تصميم المدرس محمد مسطو'),
              subtitle: const Text('اضغط للتواصل عبر واتساب'),
              onTap: openWhatsApp(context),
            ),
          ]),
        ),
      );
}

class _Act extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const _Act(this.icon, this.label, this.onTap);
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 68,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: onTap == null ? Colors.grey.shade400 : null),
            Text(label, style: TextStyle(fontSize: 12, color: onTap == null ? Colors.grey.shade400 : null)),
          ]),
        ),
      );
}

class _NodeBox extends StatelessWidget {
  final N n;
  final Color color;
  final bool selected;
  final VoidCallback onTap, onEdit, onToggle;
  const _NodeBox({required this.n, required this.color, required this.selected, required this.onTap, required this.onEdit, required this.onToggle});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        onDoubleTap: onEdit,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Color.alphaBlend(color.withValues(alpha: 0.15), Colors.white),
            border: Border.all(color: color, width: selected ? 3 : 1.5),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(children: [
            if (n.mark.isNotEmpty) Padding(padding: const EdgeInsetsDirectional.only(end: 4), child: Text(n.mark)),
            Expanded(child: Text(n.text, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center)),
            if (n.kids.isNotEmpty)
              InkWell(
                onTap: onToggle,
                child: Icon(n.collapsed ? Icons.add_circle_outline : Icons.remove_circle_outline, size: 20, color: color),
              ),
          ]),
        ),
      );
}

class _Lines extends CustomPainter {
  final N root;
  final Map<N, Rect> r;
  final bool vertical;
  _Lines(this.root, this.r, this.vertical);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = Colors.grey
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    void go(N n) {
      if (n.collapsed) return;
      for (final k in n.kids) {
        final path = Path();
        if (vertical) {
          final a = Offset(r[n]!.center.dx, r[n]!.bottom), b = Offset(r[k]!.center.dx, r[k]!.top);
          final m = (a.dy + b.dy) / 2;
          path..moveTo(a.dx, a.dy)..cubicTo(a.dx, m, b.dx, m, b.dx, b.dy);
        } else {
          final a = Offset(r[n]!.left, r[n]!.center.dy), b = Offset(r[k]!.right, r[k]!.center.dy);
          final m = (a.dx + b.dx) / 2;
          path..moveTo(a.dx, a.dy)..cubicTo(m, a.dy, m, b.dy, b.dx, b.dy);
        }
        c.drawPath(path, p);
        go(k);
      }
    }
    go(root);
  }
  @override
  bool shouldRepaint(covariant _Lines o) => true;
}
