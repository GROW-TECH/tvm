// lib/views/screens/screen8_thanks.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'screen1_logo.dart';
import '../../state/providers.dart'; // adjust path if your providers file is elsewhere

class Screen8Thanks extends ConsumerStatefulWidget {
  final String teaId;

  const Screen8Thanks({required this.teaId, Key? key}) : super(key: key);

  @override
  _Screen8ThanksState createState() => _Screen8ThanksState();
}

class _Screen8ThanksState extends ConsumerState<Screen8Thanks> {
  Timer? _returnTimer;

  @override
  void initState() {
    super.initState();

    // Clear the cart immediately so next cycle starts empty.
    // Use a microtask to ensure widget is mounted and ref is available.
    Future.microtask(() {
      try {
        // If your provider uses a different API, replace this call.
        ref.read(cartProvider.notifier).clear();
      } catch (e) {
        // If clearing fails, print for debugging but continue
        // (do not block user).
        // ignore: avoid_print
        print('Warning: failed to clear cart in Screen8Thanks: $e');
      }
    });

    // Wait 3 seconds then go back to Screen1Logo (fresh app start)
    _returnTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => Screen1Logo()),
            (route) => false,
      );
    });
  }

  @override
  void dispose() {
    _returnTimer?.cancel();
    super.dispose();
  }

  String _teaImageForId(String id) {
    switch (id) {
      case 'green_tea':
      case 'tea_green':
      case 'tea_green.png':
        return 'assets/images/tea_green.png';
      case 'lemon_tea':
      case 'tea_lemon':
        return 'assets/images/tea_lemon.png';
      case 'cardamom_tea':
      case 'tea_cardamom':
        return 'assets/images/tea_cardamom.png';
      case 'ginger_tea':
      case 'tea_ginger':
        return 'assets/images/tea_ginger.png';
      case 'black_tea':
      case 'tea_black':
        return 'assets/images/tea_black.png';
      case 'masala_tea':
      case 'tea_masala':
        return 'assets/images/tea_masala.png';
      default:
        return 'assets/images/tea_green.png';
    }
  }

  @override
  Widget build(BuildContext context) {
    final imgPath = _teaImageForId(widget.teaId);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Thank you!',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange,
                ),
              ),
              const SizedBox(height: 20),
              Image.asset(
                imgPath,
                width: 360,
                height: 360,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 24),
              Text(
                'Enjoy your ${widget.teaId.replaceAll('_', ' ')}!',
                style: const TextStyle(
                  fontSize: 22,
                  color: Colors.brown,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
