import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'views/screens/screen_router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ProviderScope(child: BrewAndBitesApp()));
}

class BrewAndBitesApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Brew & Bites',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: Colors.green[700],
        scaffoldBackgroundColor: Color(0xFFF8F4F8),
        fontFamily: 'Roboto',
      ),
      home: AppRouter(),
    );
  }
}
