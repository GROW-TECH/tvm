// lib/views/screens/screen1_logo.dart
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'screen2_menu.dart';
import 'package:intl/intl.dart';

class Screen1Logo extends StatefulWidget {
  @override
  _Screen1LogoState createState() => _Screen1LogoState();
}

class _Screen1LogoState extends State<Screen1Logo> {
  late Timer _clockTimer;
  String _timeStr = '';

  @override
  void initState() {
    super.initState();
    _updateTime();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) => _updateTime());
  }

  void _updateTime() {
    setState(() {
      _timeStr = DateFormat.Hms().format(
        DateTime.now().toUtc().add(const Duration(hours: 8)), // SG time UTC+8
      );
    });
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    // cap image height so it never forces overflow
    final imageHeight = min(320.0, screenHeight * 0.42);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFDFCFB), Color(0xFFE2D1C3)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
            child: Column(
              children: [
                // Top bar with logo, title and clock
                Row(
                  children: [
                    Image.asset('assets/images/logo.jpeg', height: 64, width: 64, fit: BoxFit.cover),
                    const SizedBox(width: 14),
                    const Text(
                      'Brew & Bites',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'SG Time: $_timeStr',
                      style: TextStyle(
                        color: Colors.green[800],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),

                // Use scroll view for safety on small screens
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 20),

                        // Responsive main image
                        Image.asset(
                          'assets/images/logo.jpeg',
                          height: imageHeight,
                          width: imageHeight,
                          fit: BoxFit.contain,
                        ),

                        const SizedBox(height: 24),
                        const Text(
                          'Welcome — choose your tea',
                          style: TextStyle(fontSize: 20, color: Colors.black87),
                        ),
                        const SizedBox(height: 28),

                        // Button fixed width for better touch target
                        SizedBox(
                          width: 320,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 18),
                              backgroundColor: Colors.green[700],
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 4,
                            ),
                            child: const Text(
                              'Go to Menu',
                              style: TextStyle(fontSize: 20, color: Colors.white),
                            ),
                            onPressed: () {
                              // navigate to Screen2Menu
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => Screen2Menu()),
                              );
                            },
                          ),
                        ),

                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
                // small footer spacer so content isn't flush to bottom
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
