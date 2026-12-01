class N {
  String text;
  String mark; // علامة (إيموجي) أو فارغ
  bool collapsed;
  int color; // -1 = تلقائي حسب العمق
  List<N> kids;
  N(this.text, {this.mark = '', this.collapsed = false, this.color = -1, List<N>? kids}) : kids = kids ?? [];

  bool contains(N x) => this == x || kids.any((k) => k.contains(x));

  N? parentOf(N n) {
    for (final k in kids) {
      if (k == n) return this;
      final p = k.parentOf(n);
      if (p != null) return p;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        't': text,
        'c': collapsed,
        if (mark.isNotEmpty) 'm': mark,
        if (color >= 0) 'col': color,
        'k': kids.map((e) => e.toJson()).toList(),
      };

  factory N.fromJson(Map<String, dynamic> j) => N(
        j['t'] as String,
        mark: j['m'] as String? ?? '',
        collapsed: j['c'] as bool? ?? false,
        color: j['col'] as int? ?? -1,
        kids: ((j['k'] as List?) ?? []).map((e) => N.fromJson(e as Map<String, dynamic>)).toList(),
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
