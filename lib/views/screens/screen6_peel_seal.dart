// lib/views/screens/screen6_peel_seal.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'screen7_fill_hotwater.dart';

class Screen6PeelSeal extends StatefulWidget {
  final String teaId;
  final int remaining;

  const Screen6PeelSeal({required this.teaId, required this.remaining, Key? key}) : super(key: key);

  @override
  _Screen6PeelSealState createState() => _Screen6PeelSealState();
}

class _Screen6PeelSealState extends State<Screen6PeelSeal> {
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(seconds: 3), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => Screen7FillHotwater(teaId: widget.teaId, remaining: widget.remaining)),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          // Make sure this file exists in assets or change the path
          Image.asset('assets/images/cup_seal.gif', width: 220, height: 220, fit: BoxFit.contain),
          SizedBox(height: 16),
          Text('Please peel the seal', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        ]),
      ),
    );
  }
}
