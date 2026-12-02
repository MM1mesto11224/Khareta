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

const _swatchColors = <Color>[
  Colors.black, Colors.white, Colors.red, Colors.pink, Colors.purple, Colors.indigo, Colors.blue,
  Colors.cyan, Colors.teal, Colors.green, Colors.yellow, Colors.orange, Colors.brown, Colors.grey,
];

/// مجال الملخص: المجال الذي يحيط به القوس + صندوق نص الملخص
class _Sum {
  final Rect span, box;
  const _Sum(this.span, this.box);
}

class _RelDraw {
  final Rect a, b;
  final String label;
  const _RelDraw(this.a, this.b, this.label);
}

class _Lay {
  final Map<N, Rect> rects;
  final Map<N, _Sum> sums;
  final Rect bb; // الحدود قبل الإزاحة
  final Size size;
  const _Lay(this.rects, this.sums, this.bb, this.size);
}

class MapPage extends StatefulWidget {
  const MapPage({super.key});
  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  N root = N('الفكرة الرئيسية');
  N? sel;
  N? relFrom; // وضع إنشاء علاقة: العقدة المصدر
  NodeStyle? painter; // فرشاة التنسيق: التنسيق المنسوخ
  N? _clip; // العقدة المنسوخة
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
      relFrom = null;
      painter = null;
    });
    Store.saveCurrent(root);
  }

  void _load(N n, {String? id, String name = 'خريطة بلا عنوان'}) {
    setState(() {
      root = n;
      sel = null;
      relFrom = null;
      painter = null;
      mapId = id;
      mapName = name;
      undo.clear();
      redo.clear();
    });
    Store.saveCurrent(root);
  }

  // ---------- البحث عن العقد ----------
  N? _parentOf(N n) {
    for (final t in [root, ...root.floats]) {
      final p = t.parentOf(n);
      if (p != null) return p;
    }
    return null;
  }

  N? _find(String id) {
    for (final t in [root, ...root.floats]) {
      for (final x in t.walk()) {
        if (x.id == id) return x;
      }
    }
    return null;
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
    final parent = sibling ? _parentOf(cur) : cur;
    if (parent == null) return _msg('هذه العقدة ليس لها فرع موازي');
    final t = await askText(context, sibling ? 'فرع موازي جديد' : 'عقدة فرعية جديدة', '');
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
    if (n == null || n == root) return;
    final p = _parentOf(n);
    _commit(() {
      if (p != null) {
        p.kids.remove(n);
      } else {
        root.floats.remove(n);
      }
      final ids = n.walk().map((e) => e.id).toSet();
      root.rels.removeWhere((r) => ids.contains(r.from) || ids.contains(r.to));
      sel = null;
    });
  }

  void _shift(int dir) {
    final n = sel;
    final p = n == null ? null : _parentOf(n);
    if (p == null) return;
    final i = p.kids.indexOf(n!), j = i + dir;
    if (j < 0 || j >= p.kids.length) return;
    _commit(() {
      p.kids[i] = p.kids[j];
      p.kids[j] = n;
    });
  }

  void _move(N a, N target) {
    final p = _parentOf(a);
    if (p == null) return;
    _commit(() {
      p.kids.remove(a);
      target.kids.add(a);
      target.collapsed = false;
      sel = a;
    });
  }

  void _duplicate() {
    final n = sel;
    if (n == null || n == root) return;
    final p = _parentOf(n);
    final c = n.clone();
    _commit(() {
      if (p != null) {
        p.kids.insert(p.kids.indexOf(n) + 1, c);
      } else {
        c.fx = n.fx + 30;
        c.fy = n.fy + 30;
        root.floats.add(c);
      }
      sel = c;
    });
  }

  void _copy() {
    final n = sel;
    if (n == null) return;
    setState(() => _clip = n.clone());
    _msg('تم نسخ العقدة مع فروعها');
  }

  void _paste() {
    final n = sel, c = _clip;
    if (n == null || c == null) return;
    _commit(() {
      final k = c.clone();
      n.kids.add(k);
      n.collapsed = false;
      sel = k;
    });
  }

  Future<void> _summaryEdit(N n) async {
    final t = await askText(context, 'نص الملخص (اتركه فارغاً للحذف)', n.summary);
    if (t == null) return;
    _commit(() => n.summary = t.trim());
  }

  Future<void> _addFloat() async {
    final t = await askText(context, 'عقدة عائمة جديدة', '');
    if (t == null || t.trim().isEmpty) return;
    final lay = _compute();
    final n = N(t.trim());
    n.fx = 0;
    n.fy = lay.bb.bottom + 40;
    _commit(() {
      root.floats.add(n);
      sel = n;
    });
  }

  // ---------- العلاقات ----------
  void _relSheet() {
    final n = sel;
    if (n == null) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(builder: (ctx, ss) {
          final mine = root.rels.where((r) => r.from == n.id || r.to == n.id).toList();
          return ListView(shrinkWrap: true, children: [
            ListTile(
              leading: const Icon(Icons.add_link),
              title: const Text('إضافة علاقة من هذه العقدة'),
              subtitle: const Text('ثم اضغط العقدة الهدف'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() {
                  relFrom = n;
                  painter = null;
                });
              },
            ),
            for (final r in mine)
              ListTile(
                leading: Icon(r.from == n.id ? Icons.call_made : Icons.call_received),
                title: Text(_relTitle(r, n)),
                trailing: IconButton(
                  tooltip: 'حذف العلاقة',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    _commit(() => root.rels.remove(r));
                    ss(() {});
                  },
                ),
              ),
          ]);
        }),
      ),
    );
  }

  String _relTitle(Rel r, N n) {
    final other = _find(r.from == n.id ? r.to : r.from);
    final lab = r.label.isEmpty ? '' : ' (${r.label})';
    return '${r.from == n.id ? 'إلى' : 'من'}: ${other?.text ?? ''}$lab';
  }

  Future<void> _finishRel(N a, N b) async {
    final t = await askText(context, 'نص العلاقة (اختياري)', '');
    if (!mounted) return;
    _commit(() => root.rels.add(Rel(a.id, b.id, (t ?? '').trim())));
  }

  void _tapNode(N n) {
    final from = relFrom;
    if (from != null && from != n) {
      setState(() => relFrom = null);
      _finishRel(from, n);
      return;
    }
    final p = painter;
    if (p != null) {
      _commit(() {
        n.st = p.copy();
        painter = null;
        sel = n;
      });
      return;
    }
    setState(() {
      sel = n;
      relFrom = null;
    });
  }

  // ---------- الألوان والعلامات ----------
  void _sheet(Widget child) => showModalBottomSheet<void>(
        context: context,
        builder: (_) => Directionality(textDirection: TextDirection.rtl, child: Padding(padding: const EdgeInsets.all(16), child: child)),
      );

  void _pickColor() {
    final n = sel;
    if (n == null) return;
    final pal = themes[root.theme % themes.length];
    _sheet(Wrap(spacing: 12, runSpacing: 12, children: [
      ActionChip(label: const Text('تلقائي'), onPressed: () { Navigator.pop(context); _commit(() => n.color = -1); }),
      for (var i = 0; i < pal.length; i++)
        GestureDetector(
          onTap: () { Navigator.pop(context); _commit(() => n.color = i); },
          child: CircleAvatar(backgroundColor: pal[i], radius: 18),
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

  // ---------- لوحة التنسيق (الخريطة / الخط / النص / العقدة) ----------
  void _styleSheet() {
    final n = sel ?? root;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      barrierColor: Colors.black12,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(builder: (ctx, ss) {
          void ch(VoidCallback f) {
            _commit(f);
            ss(() {});
          }

          return SizedBox(
            height: 430,
            child: DefaultTabController(
              length: 4,
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Text('تنسيق: ${n.text}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                const TabBar(tabs: [Tab(text: 'الخريطة'), Tab(text: 'الخط'), Tab(text: 'النص'), Tab(text: 'العقدة')]),
                Expanded(child: TabBarView(children: [_mapTab(ch, ss), _lineTab(n, ch), _textTab(n, ch), _topicTab(n, ch)])),
              ]),
            ),
          );
        }),
      ),
    );
  }

  Widget _mapTab(void Function(VoidCallback) ch, StateSetter ss) => ListView(children: [
        _row('الخلفية', _swatches(root.bg, (v) => ch(() => root.bg = v))),
        _row(
          'سمة الألوان',
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (var i = 0; i < themes.length; i++)
              GestureDetector(
                onTap: () => ch(() => root.theme = i),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    border: Border.all(color: root.theme == i ? Colors.black : Colors.black26, width: root.theme == i ? 3 : 1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var j = 0; j < 4; j++) Padding(padding: const EdgeInsets.all(1), child: CircleAvatar(radius: 8, backgroundColor: themes[i][j])),
                  ]),
                ),
              ),
          ]),
        ),
        _row(
          'الهيكل',
          Wrap(spacing: 8, children: [
            ChoiceChip(
              label: const Text('أفقي (خريطة)'),
              selected: !vertical,
              onSelected: (_) {
                setState(() => vertical = false);
                ss(() {});
              },
            ),
            ChoiceChip(
              label: const Text('عمودي (هيكل)'),
              selected: vertical,
              onSelected: (_) {
                setState(() => vertical = true);
                ss(() {});
              },
            ),
          ]),
        ),
      ]);

  Widget _lineTab(N n, void Function(VoidCallback) ch) => ListView(children: [
        if (n == root || root.floats.contains(n))
          const Padding(padding: EdgeInsets.all(16), child: Text('اختر عقدة فرعية لتنسيق الخط الواصل إليها.')),
        _row('لون الخط', _swatches(n.st.lcolor, (v) => ch(() => n.st.lcolor = v))),
        _row('السماكة', _Stepper(n.st.lw > 0 ? n.st.lw : 2, 1, 8, (v) => ch(() => n.st.lw = v))),
      ]);

  Widget _textTab(N n, void Function(VoidCallback) ch) {
    final s = n.st;
    Widget tog(IconData i, bool v, void Function(bool) apply) => FilterChip(
          label: Icon(i, size: 20),
          selected: v,
          showCheckmark: false,
          onSelected: (b) => ch(() => apply(b)),
        );
    return ListView(children: [
      _row(
        'النمط',
        Wrap(spacing: 8, children: [
          tog(Icons.format_bold, s.bold, (b) => s.bold = b),
          tog(Icons.format_italic, s.italic, (b) => s.italic = b),
          tog(Icons.format_underlined, s.underline, (b) => s.underline = b),
          tog(Icons.strikethrough_s, s.strike, (b) => s.strike = b),
        ]),
      ),
      _row(
        'المحاذاة',
        Wrap(spacing: 8, children: [
          for (final e in const [(1, Icons.format_align_right), (0, Icons.format_align_center), (2, Icons.format_align_left)])
            ChoiceChip(
              label: Icon(e.$2, size: 20),
              selected: s.align == e.$1,
              showCheckmark: false,
              onSelected: (_) => ch(() => s.align = e.$1),
            ),
        ]),
      ),
      _row('حجم الخط', _Stepper(s.size > 0 ? s.size : 14, 10, 24, (v) => ch(() => s.size = v))),
      _row('لون النص', _swatches(s.tcolor, (v) => ch(() => s.tcolor = v))),
    ]);
  }

  Widget _topicTab(N n, void Function(VoidCallback) ch) {
    final s = n.st;
    return ListView(children: [
      _row('لون التعبئة', _swatches(s.fill, (v) => ch(() => s.fill = v))),
      _row(
        'الشكل',
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final e in const [(0, 'مدوّر'), (1, 'مستطيل'), (2, 'كبسولة'), (3, 'مائل')])
            ChoiceChip(label: Text(e.$2), selected: s.shape == e.$1, onSelected: (_) => ch(() => s.shape = e.$1)),
        ]),
      ),
      _row('لون الإطار', _swatches(s.bcolor, (v) => ch(() => s.bcolor = v))),
      _row('سماكة الإطار', _Stepper(s.bw < 0 ? 2 : s.bw, 0, 6, (v) => ch(() => s.bw = v))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => ch(() => n.st = NodeStyle()),
            icon: const Icon(Icons.restart_alt),
            label: const Text('إعادة تنسيق العقدة للافتراضي'),
          ),
        ),
      ),
    ]);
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

  /// تخطيط شجرة واحدة، يبدأ من (0,0)
  Map<N, Rect> _layoutTree(N top) {
    final pos = <N, Rect>{};
    _place(top, 0, 0, pos);
    if (vertical) return pos;
    final maxR = pos.values.map((r) => r.right).reduce(math.max);
    return {for (final e in pos.entries) e.key: Rect.fromLTWH(maxR - e.value.right, e.value.top, _w, _h)};
  }

  _Lay _compute() {
    final all = <N, Rect>{};
    all.addAll(_layoutTree(root));
    for (final f in root.floats) {
      for (final e in _layoutTree(f).entries) {
        all[e.key] = e.value.shift(Offset(f.fx, f.fy));
      }
    }
    final sums = <N, _Sum>{};
    void sumWalk(N n) {
      if (n.summary.isNotEmpty) {
        var span = all[n]!;
        void grow(N x) {
          span = span.expandToInclude(all[x]!);
          if (!x.collapsed) {
            for (final k in x.kids) {
              grow(k);
            }
          }
        }

        grow(n);
        const bw = _w * 0.8;
        final box = vertical
            ? Rect.fromLTWH(span.center.dx - bw / 2, span.bottom + 38, bw, _h)
            : Rect.fromLTWH(span.left - 36 - bw, span.center.dy - _h / 2, bw, _h);
        sums[n] = _Sum(span, box);
      }
      if (!n.collapsed) {
        for (final k in n.kids) {
          sumWalk(k);
        }
      }
    }

    sumWalk(root);
    for (final f in root.floats) {
      sumWalk(f);
    }
    var bb = all.values.first;
    for (final r in all.values) {
      bb = bb.expandToInclude(r);
    }
    for (final s in sums.values) {
      bb = bb.expandToInclude(s.box).expandToInclude(s.span.inflate(14));
    }
    final off = Offset(20 - bb.left, 20 - bb.top);
    return _Lay(
      {for (final e in all.entries) e.key: e.value.shift(off)},
      {for (final e in sums.entries) e.key: _Sum(e.value.span.shift(off), e.value.box.shift(off))},
      bb,
      Size(bb.width + 40, bb.height + 40),
    );
  }

  Widget _nodeWidget(N n, Rect r, int depth) {
    final pal = themes[root.theme % themes.length];
    final color = pal[(n.color >= 0 ? n.color : depth) % pal.length];
    Widget box(bool selected) => _NodeBox(
          n: n,
          color: color,
          selected: selected,
          onTap: () => _tapNode(n),
          onEdit: () {
            sel = n;
            _edit();
          },
          onToggle: () => _commit(() => n.collapsed = !n.collapsed),
        );
    final fixed = n == root || root.floats.contains(n);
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
          maxSimultaneousDrags: fixed ? 0 : 1,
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

  /// مقبض تحريك العقدة العائمة
  Widget _floatHandle(N f, Rect r) => Positioned(
        left: r.left - 12,
        top: r.top - 14,
        child: GestureDetector(
          onPanStart: (_) {
            undo.add(jsonEncode(root.toJson()));
            redo.clear();
          },
          onPanUpdate: (d) {
            final sc = _tc.value.getMaxScaleOnAxis();
            setState(() {
              f.fx = math.max(0.0, f.fx + d.delta.dx / sc);
              f.fy = math.max(0.0, f.fy + d.delta.dy / sc);
            });
          },
          onPanEnd: (_) => Store.saveCurrent(root),
          child: const CircleAvatar(
            radius: 12,
            backgroundColor: Colors.teal,
            child: Icon(Icons.open_with, size: 14, color: Colors.white),
          ),
        ),
      );

  Widget _summaryBox(N n, Rect r) => Positioned.fromRect(
        rect: r,
        child: GestureDetector(
          onTap: () => _summaryEdit(n),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.teal, width: 2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(n.summary, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final lay = _compute();
    final depth = <N, int>{};
    void walk(N n, int d) {
      depth[n] = d;
      for (final k in n.kids) {
        walk(k, d + 1);
      }
    }

    walk(root, 0);
    for (final f in root.floats) {
      walk(f, 0);
    }
    final idRect = {for (final e in lay.rects.entries) e.key.id: e.value};
    final rels = <_RelDraw>[];
    for (final r in root.rels) {
      final a = idRect[r.from], b = idRect[r.to];
      if (a != null && b != null) rels.add(_RelDraw(a, b, r.label));
    }
    final nodes = <Widget>[];
    for (final e in lay.rects.entries) {
      nodes.add(_nodeWidget(e.key, e.value, depth[e.key] ?? 0));
      if (root.floats.contains(e.key)) nodes.add(_floatHandle(e.key, e.value));
    }
    for (final e in lay.sums.entries) {
      nodes.add(_summaryBox(e.key, e.value.box));
    }

    final body = InteractiveViewer(
      transformationController: _tc,
      constrained: false,
      minScale: 0.3,
      maxScale: 3,
      boundaryMargin: const EdgeInsets.all(400),
      child: RepaintBoundary(
        key: _mapKey,
        child: Container(
          color: root.bg != 0 ? Color(root.bg) : Colors.white,
          width: lay.size.width,
          height: lay.size.height,
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _Lines([root, ...root.floats], lay.rects, vertical, lay.sums, rels))),
            ...nodes,
          ]),
        ),
      ),
    );

    final mode = relFrom != null || painter != null;

    return Scaffold(
      drawer: _drawer(),
      appBar: AppBar(
        titleSpacing: 0,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(mapName == 'خريطة بلا عنوان' ? 'مصمم خارطة المفاهيم' : mapName),
        ),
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
      body: Stack(fit: StackFit.expand, children: [
        CallbackShortcuts(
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
        if (mode)
          Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: Center(
              child: InputChip(
                backgroundColor: Colors.amber.shade100,
                label: Text(relFrom != null ? 'اختر العقدة الهدف للعلاقة' : 'اختر العقدة لتطبيق التنسيق عليها'),
                onDeleted: () => setState(() {
                  relFrom = null;
                  painter = null;
                }),
              ),
            ),
          ),
      ]),
      bottomNavigationBar: Material(
        elevation: 8,
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CreditBar(),
            SizedBox(
              height: 62,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                _Act(Icons.subdirectory_arrow_left, 'فرع', _add),
                _Act(Icons.call_split, 'فرع موازي', sel == null ? null : () => _add(sibling: true)),
                _Act(Icons.edit, 'تعديل', sel == null ? null : _edit),
                _Act(Icons.tune, 'تنسيق', _styleSheet),
                _Act(Icons.palette_outlined, 'لون', sel == null ? null : _pickColor),
                _Act(Icons.emoji_objects_outlined, 'علامة', sel == null ? null : _pickMark),
                _Act(Icons.data_array, 'ملخص', sel == null ? null : () => _summaryEdit(sel!)),
                _Act(Icons.link, 'علاقة', sel == null ? null : _relSheet, active: relFrom != null),
                _Act(Icons.open_with, 'عائمة', _addFloat),
                _Act(
                  Icons.format_paint,
                  'فرشاة',
                  (sel == null && painter == null)
                      ? null
                      : () => setState(() {
                            painter = painter == null ? sel!.st.copy() : null;
                            relFrom = null;
                          }),
                  active: painter != null,
                ),
                _Act(Icons.copy_all, 'تكرار', sel == null || sel == root ? null : _duplicate),
                _Act(Icons.content_copy, 'نسخ', sel == null ? null : _copy),
                _Act(Icons.content_paste, 'لصق', sel == null || _clip == null ? null : _paste),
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
              subtitle: Text('Tab فرع · Enter فرع موازي · F2 تعديل · Delete حذف · Ctrl+Z/Y'),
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

Widget _row(String label, Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 92, child: Padding(padding: const EdgeInsets.only(top: 6), child: Text(label))),
        Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: child)),
      ]),
    );

Widget _swatches(int cur, void Function(int) pick) => Wrap(spacing: 10, runSpacing: 10, children: [
      GestureDetector(
        onTap: () => pick(0),
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: cur == 0 ? Colors.black : Colors.grey, width: cur == 0 ? 3 : 1),
          ),
          child: const Icon(Icons.block, size: 16, color: Colors.grey),
        ),
      ),
      for (final c in _swatchColors)
        GestureDetector(
          onTap: () => pick(c.toARGB32()),
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: c,
              shape: BoxShape.circle,
              border: Border.all(color: cur == c.toARGB32() ? Colors.black : Colors.black26, width: cur == c.toARGB32() ? 3 : 1),
            ),
          ),
        ),
    ]);

class _Stepper extends StatelessWidget {
  final int value, min, max;
  final ValueChanged<int> onChanged;
  const _Stepper(this.value, this.min, this.max, this.onChanged);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: value > min ? () => onChanged(value - 1) : null),
        SizedBox(width: 30, child: Text('$value', textAlign: TextAlign.center)),
        IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: value < max ? () => onChanged(value + 1) : null),
      ]);
}

class _Act extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
  const _Act(this.icon, this.label, this.onTap, {this.active = false});
  @override
  Widget build(BuildContext context) {
    final c = onTap == null ? Colors.grey.shade400 : (active ? Colors.teal : null);
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 72,
        color: active ? Colors.teal.withValues(alpha: 0.12) : null,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: c),
          Text(label, maxLines: 1, style: TextStyle(fontSize: 12, color: c)),
        ]),
      ),
    );
  }
}

OutlinedBorder _shape(int s, BorderSide side) {
  switch (s) {
    case 1:
      return RoundedRectangleBorder(side: side);
    case 2:
      return StadiumBorder(side: side);
    case 3:
      return BeveledRectangleBorder(side: side, borderRadius: BorderRadius.circular(12));
    default:
      return RoundedRectangleBorder(side: side, borderRadius: BorderRadius.circular(10));
  }
}

class _NodeBox extends StatelessWidget {
  final N n;
  final Color color;
  final bool selected;
  final VoidCallback onTap, onEdit, onToggle;
  const _NodeBox({required this.n, required this.color, required this.selected, required this.onTap, required this.onEdit, required this.onToggle});
  @override
  Widget build(BuildContext context) {
    final s = n.st;
    final fill = s.fill != 0 ? Color(s.fill) : Color.alphaBlend(color.withValues(alpha: 0.15), Colors.white);
    final bc = s.bcolor != 0 ? Color(s.bcolor) : color;
    final bw = s.bw < 0 ? 1.5 : s.bw.toDouble();
    final total = bw + (selected ? 2.0 : 0.0);
    final side = total <= 0 ? BorderSide.none : BorderSide(color: bc, width: total);
    final deco = <TextDecoration>[
      if (s.underline) TextDecoration.underline,
      if (s.strike) TextDecoration.lineThrough,
    ];
    final ts = TextStyle(
      fontWeight: s.bold ? FontWeight.bold : null,
      fontStyle: s.italic ? FontStyle.italic : null,
      decoration: deco.isEmpty ? null : TextDecoration.combine(deco),
      fontSize: s.size > 0 ? s.size.toDouble() : null,
      color: s.tcolor != 0 ? Color(s.tcolor) : null,
    );
    final ta = s.align == 1 ? TextAlign.right : (s.align == 2 ? TextAlign.left : TextAlign.center);
    return GestureDetector(
      onTap: onTap,
      onDoubleTap: onEdit,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: ShapeDecoration(color: fill, shape: _shape(s.shape, side)),
        child: Row(children: [
          if (n.mark.isNotEmpty) Padding(padding: const EdgeInsetsDirectional.only(end: 4), child: Text(n.mark)),
          Expanded(child: Text(n.text, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: ta, style: ts)),
          if (n.kids.isNotEmpty)
            InkWell(
              onTap: onToggle,
              child: Icon(n.collapsed ? Icons.add_circle_outline : Icons.remove_circle_outline, size: 20, color: color),
            ),
        ]),
      ),
    );
  }
}

class _Lines extends CustomPainter {
  final List<N> tops;
  final Map<N, Rect> r;
  final bool vertical;
  final Map<N, _Sum> sums;
  final List<_RelDraw> rels;
  _Lines(this.tops, this.r, this.vertical, this.sums, this.rels);

  Path _bracket(_Sum s) {
    final sp = s.span;
    final p = Path();
    if (vertical) {
      final y0 = sp.bottom + 8, l = sp.left, rr = sp.right, m = sp.center.dx;
      p
        ..moveTo(l, y0)
        ..quadraticBezierTo(l, y0 + 8, l + 10, y0 + 8)
        ..lineTo(m - 10, y0 + 8)
        ..quadraticBezierTo(m, y0 + 8, m, y0 + 16)
        ..quadraticBezierTo(m, y0 + 8, m + 10, y0 + 8)
        ..lineTo(rr - 10, y0 + 8)
        ..quadraticBezierTo(rr, y0 + 8, rr, y0)
        ..moveTo(m, y0 + 16)
        ..lineTo(m, s.box.top);
    } else {
      final x0 = sp.left - 8, t = sp.top, b = sp.bottom, m = sp.center.dy;
      p
        ..moveTo(x0, t)
        ..quadraticBezierTo(x0 - 8, t, x0 - 8, t + 10)
        ..lineTo(x0 - 8, m - 10)
        ..quadraticBezierTo(x0 - 8, m, x0 - 16, m)
        ..quadraticBezierTo(x0 - 8, m, x0 - 8, m + 10)
        ..lineTo(x0 - 8, b - 10)
        ..quadraticBezierTo(x0 - 8, b, x0, b)
        ..moveTo(x0 - 16, m)
        ..lineTo(s.box.right, m);
    }
    return p;
  }

  List<Offset> _sides(Rect q) => [q.centerLeft, q.centerRight, q.topCenter, q.bottomCenter];

  void _rel(Canvas c, _RelDraw d) {
    final sa = _sides(d.a), sb = _sides(d.b);
    var p = sa[0], q = sb[0];
    var best = double.infinity;
    for (final x in sa) {
      for (final y in sb) {
        final dist = (x - y).distance;
        if (dist < best) {
          best = dist;
          p = x;
          q = y;
        }
      }
    }
    final mid = Offset((p.dx + q.dx) / 2, (p.dy + q.dy) / 2);
    final dv = q - p;
    final len = dv.distance == 0 ? 1.0 : dv.distance;
    final nrm = Offset(-dv.dy / len, dv.dx / len);
    final ctrl = mid + nrm * math.min(60.0, len * 0.3);
    final path = Path()
      ..moveTo(p.dx, p.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, q.dx, q.dy);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.teal.shade700
      ..strokeWidth = 2;
    final ms = path.computeMetrics().toList();
    if (ms.isEmpty) return;
    final metric = ms.first;
    var pos = 0.0;
    while (pos < metric.length) {
      c.drawPath(metric.extractPath(pos, math.min(pos + 8, metric.length)), paint);
      pos += 14;
    }
    final tan = metric.getTangentForOffset(metric.length);
    if (tan != null) {
      final ang = math.atan2(tan.vector.dy, tan.vector.dx);
      final e = tan.position;
      final a1 = ang + math.pi - 0.45, a2 = ang + math.pi + 0.45;
      final head = Path()
        ..moveTo(e.dx, e.dy)
        ..lineTo(e.dx + 12 * math.cos(a1), e.dy + 12 * math.sin(a1))
        ..lineTo(e.dx + 12 * math.cos(a2), e.dy + 12 * math.sin(a2))
        ..close();
      c.drawPath(head, Paint()..color = Colors.teal.shade700);
    }
    if (d.label.isNotEmpty) {
      final mp = metric.getTangentForOffset(metric.length / 2);
      if (mp != null) {
        final tp = TextPainter(
          text: TextSpan(text: d.label, style: const TextStyle(color: Colors.black87, fontSize: 12, backgroundColor: Colors.white)),
          textDirection: TextDirection.rtl,
        )..layout();
        tp.paint(c, mp.position - Offset(tp.width / 2, tp.height / 2));
      }
    }
  }

  @override
  void paint(Canvas c, Size sz) {
    void go(N n) {
      if (n.collapsed) return;
      for (final k in n.kids) {
        final p = Paint()
          ..style = PaintingStyle.stroke
          ..color = k.st.lcolor != 0 ? Color(k.st.lcolor) : Colors.grey
          ..strokeWidth = k.st.lw > 0 ? k.st.lw.toDouble() : 2;
        final path = Path();
        if (vertical) {
          final a = Offset(r[n]!.center.dx, r[n]!.bottom), b = Offset(r[k]!.center.dx, r[k]!.top);
          final m = (a.dy + b.dy) / 2;
          path
            ..moveTo(a.dx, a.dy)
            ..cubicTo(a.dx, m, b.dx, m, b.dx, b.dy);
        } else {
          final a = Offset(r[n]!.left, r[n]!.center.dy), b = Offset(r[k]!.right, r[k]!.center.dy);
          final m = (a.dx + b.dx) / 2;
          path
            ..moveTo(a.dx, a.dy)
            ..cubicTo(m, a.dy, m, b.dy, b.dx, b.dy);
        }
        c.drawPath(path, p);
        go(k);
      }
    }

    for (final t in tops) {
      go(t);
    }
    final sp = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.teal
      ..strokeWidth = 2;
    for (final s in sums.values) {
      c.drawPath(_bracket(s), sp);
    }
    for (final d in rels) {
      _rel(c, d);
    }
  }

  @override
  bool shouldRepaint(covariant _Lines o) => true;
}
