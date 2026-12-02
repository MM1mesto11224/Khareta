int _idc = 0;
String newId() => '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_idc++).toRadixString(36)}';

/// تنسيق عقدة واحدة (القيمة 0 أو -1 تعني: تلقائي)
class NodeStyle {
  bool bold, italic, underline, strike;
  int align; // 0 وسط، 1 يمين، 2 يسار
  int size; // حجم الخط، 0 = تلقائي
  int tcolor, fill, bcolor; // ألوان ARGB، 0 = تلقائي
  int bw; // سماكة الإطار، -1 = تلقائي
  int shape; // 0 مدوّر، 1 مستطيل، 2 كبسولة، 3 مائل
  int lcolor, lw; // لون وسماكة الخط الواصل إلى العقدة

  NodeStyle({
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.align = 0,
    this.size = 0,
    this.tcolor = 0,
    this.fill = 0,
    this.bcolor = 0,
    this.bw = -1,
    this.shape = 0,
    this.lcolor = 0,
    this.lw = 0,
  });

  NodeStyle copy() => NodeStyle(
        bold: bold,
        italic: italic,
        underline: underline,
        strike: strike,
        align: align,
        size: size,
        tcolor: tcolor,
        fill: fill,
        bcolor: bcolor,
        bw: bw,
        shape: shape,
        lcolor: lcolor,
        lw: lw,
      );

  bool get isDefault =>
      !bold && !italic && !underline && !strike && align == 0 && size == 0 && tcolor == 0 && fill == 0 && bcolor == 0 && bw == -1 && shape == 0 && lcolor == 0 && lw == 0;

  Map<String, dynamic> toJson() => {
        if (bold) 'b': true,
        if (italic) 'i': true,
        if (underline) 'u': true,
        if (strike) 's': true,
        if (align != 0) 'a': align,
        if (size != 0) 'z': size,
        if (tcolor != 0) 'tc': tcolor,
        if (fill != 0) 'f': fill,
        if (bcolor != 0) 'bc': bcolor,
        if (bw != -1) 'bw': bw,
        if (shape != 0) 'sh': shape,
        if (lcolor != 0) 'lc': lcolor,
        if (lw != 0) 'lw': lw,
      };

  factory NodeStyle.fromJson(Map<String, dynamic>? j) {
    if (j == null) return NodeStyle();
    return NodeStyle(
      bold: j['b'] as bool? ?? false,
      italic: j['i'] as bool? ?? false,
      underline: j['u'] as bool? ?? false,
      strike: j['s'] as bool? ?? false,
      align: j['a'] as int? ?? 0,
      size: j['z'] as int? ?? 0,
      tcolor: j['tc'] as int? ?? 0,
      fill: j['f'] as int? ?? 0,
      bcolor: j['bc'] as int? ?? 0,
      bw: j['bw'] as int? ?? -1,
      shape: j['sh'] as int? ?? 0,
      lcolor: j['lc'] as int? ?? 0,
      lw: j['lw'] as int? ?? 0,
    );
  }
}

/// علاقة (سهم منقّط) بين عقدتين
class Rel {
  final String from, to;
  String label;
  Rel(this.from, this.to, [this.label = '']);

  Map<String, dynamic> toJson() => {'a': from, 'b': to, if (label.isNotEmpty) 'l': label};

  factory Rel.fromJson(Map<String, dynamic> j) => Rel(j['a'] as String, j['b'] as String, j['l'] as String? ?? '');
}

class N {
  final String id;
  String text;
  String mark; // علامة (إيموجي) أو فارغ
  bool collapsed;
  int color; // -1 = تلقائي حسب العمق
  String summary; // نص الملخص (فارغ = بلا ملخص)
  NodeStyle st;
  double fx, fy; // موضع العقدة العائمة (يُستعمل لجذور العقد العائمة فقط)
  List<N> kids;

  // خاصة بالعقدة الرئيسية فقط: عقد عائمة وعلاقات وخلفية وسمة ألوان
  List<N> floats;
  List<Rel> rels;
  int bg; // لون الخلفية ARGB، 0 = أبيض
  int theme;

  N(
    this.text, {
    this.mark = '',
    this.collapsed = false,
    this.color = -1,
    this.summary = '',
    NodeStyle? st,
    String? id,
    this.fx = 0,
    this.fy = 0,
    List<N>? kids,
    List<N>? floats,
    List<Rel>? rels,
    this.bg = 0,
    this.theme = 0,
  })  : st = st ?? NodeStyle(),
        id = id ?? newId(),
        kids = kids ?? [],
        floats = floats ?? [],
        rels = rels ?? [];

  bool contains(N x) => this == x || kids.any((k) => k.contains(x));

  Iterable<N> walk() sync* {
    yield this;
    for (final k in kids) {
      yield* k.walk();
    }
  }

  N? parentOf(N n) {
    for (final k in kids) {
      if (k == n) return this;
      final p = k.parentOf(n);
      if (p != null) return p;
    }
    return null;
  }

  /// نسخة عميقة بمعرّفات جديدة
  N clone() => N(
        text,
        mark: mark,
        collapsed: collapsed,
        color: color,
        summary: summary,
        st: st.copy(),
        kids: kids.map((k) => k.clone()).toList(),
      );

  Map<String, dynamic> toJson() => {
        'i': id,
        't': text,
        'c': collapsed,
        if (mark.isNotEmpty) 'm': mark,
        if (color >= 0) 'col': color,
        if (summary.isNotEmpty) 'sm': summary,
        if (!st.isDefault) 'st': st.toJson(),
        if (fx != 0) 'x': fx,
        if (fy != 0) 'y': fy,
        'k': kids.map((e) => e.toJson()).toList(),
        if (floats.isNotEmpty) 'fl': floats.map((e) => e.toJson()).toList(),
        if (rels.isNotEmpty) 'rl': rels.map((e) => e.toJson()).toList(),
        if (bg != 0) 'bg': bg,
        if (theme != 0) 'th': theme,
      };

  factory N.fromJson(Map<String, dynamic> j) => N(
        j['t'] as String,
        id: j['i'] as String?,
        mark: j['m'] as String? ?? '',
        collapsed: j['c'] as bool? ?? false,
        color: j['col'] as int? ?? -1,
        summary: j['sm'] as String? ?? '',
        st: NodeStyle.fromJson(j['st'] as Map<String, dynamic>?),
        fx: (j['x'] as num?)?.toDouble() ?? 0,
        fy: (j['y'] as num?)?.toDouble() ?? 0,
        kids: ((j['k'] as List?) ?? []).map((e) => N.fromJson(e as Map<String, dynamic>)).toList(),
        floats: ((j['fl'] as List?) ?? []).map((e) => N.fromJson(e as Map<String, dynamic>)).toList(),
        rels: ((j['rl'] as List?) ?? []).map((e) => Rel.fromJson(e as Map<String, dynamic>)).toList(),
        bg: j['bg'] as int? ?? 0,
        theme: j['th'] as int? ?? 0,
      );
}

/// قوالب جاهزة (الفكرة مأخوذة من قوالب المواد في «صانع الامتحانات»)
final Map<String, N Function()> templates = {
  'هيكل درس': () => N('عنوان الدرس', kids: [
        N('الأهداف'),
        N('المفاهيم الأساسية', kids: [N('مفهوم 1'), N('مفهوم 2')]),
        N('أمثلة'),
        N('أنشطة وتقويم'),
      ]),
  'مقارنة': () => N('المقارنة', kids: [
        N('الأول', kids: [N('أوجه الشبه'), N('أوجه الاختلاف')]),
        N('الثاني', kids: [N('أوجه الشبه'), N('أوجه الاختلاف')]),
      ]),
  'سبب ونتيجة': () => N('الظاهرة', kids: [
        N('الأسباب', kids: [N('سبب 1'), N('سبب 2')]),
        N('النتائج', kids: [N('نتيجة 1'), N('نتيجة 2')]),
      ]),
};
