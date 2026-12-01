import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'map_page.dart';

void main() => runApp(const MindApp());

class MindApp extends StatelessWidget {
  const MindApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'مصمم خارطة المفاهيم',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
        home: const Directionality(textDirection: TextDirection.rtl, child: MapPage()),
      );
}
