import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const _waNumber = '963944943481'; // 0944943481 بصيغة دولية (سوريا)
const _waUrl = 'https://wa.me/$_waNumber';
const _tgUrl = 'https://t.me/mohammed1mesto';
const _fbUrl = 'https://www.facebook.com/Mohammed1mesto';

Future<void> _open(BuildContext context, String url) async {
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر فتح الرابط')));
  }
}

VoidCallback openWhatsApp(BuildContext context) => () => _open(context, _waUrl);

/// شريط صغير أسفل التطبيق: العبارة (واتساب) + رموز التواصل
class CreditBar extends StatelessWidget {
  const CreditBar({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurfaceVariant;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          border: Border(top: BorderSide(color: cs.outlineVariant)),
        ),
        child: Row(children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => _open(context, _waUrl),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'من تصميم المدرس محمد مسطو',
                      maxLines: 1,
                      style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ),
          ),
          _Dot(Icons.chat_rounded, const Color(0xFF25D366), 'واتساب', _waUrl),
          _Dot(Icons.send_rounded, const Color(0xFF229ED9), 'تيليغرام', _tgUrl),
          _Dot(Icons.facebook, const Color(0xFF1877F2), 'فيسبوك', _fbUrl),
        ]),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.icon, this.color, this.tip, this.url);
  final IconData icon;
  final Color color;
  final String tip;
  final String url;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _open(context, url),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            child: Icon(icon, size: 17, color: color),
          ),
        ),
      );
}
