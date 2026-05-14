// lib/views/screens/screen7_fill_hotwater.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'screen5_payment_done.dart';
import 'screen8_thanks.dart';
import '../../services/pi_service.dart';

class Screen7FillHotwater extends StatefulWidget {
  final String teaId;
  final int remaining;

  const Screen7FillHotwater({required this.teaId, required this.remaining, Key? key}) : super(key: key);

  @override
  _Screen7FillHotwaterState createState() => _Screen7FillHotwaterState();
}

class _Screen7FillHotwaterState extends State<Screen7FillHotwater> {
  final PiService _pi = PiService();

  @override
  void initState() {
    super.initState();
    // Optionally ensure heater/solenoid state already managed by Pi code.
    // Show filling animation for 5 seconds then continue loop
    Future.delayed(Duration(seconds: 5), () {
      if (widget.remaining > 0) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => Screen5PaymentDone(teaId: widget.teaId, qty: widget.remaining)),
        );
      } else {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => Screen8Thanks(teaId: widget.teaId)));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Image.asset('assets/images/fill_hotwater.gif', width: 220, height: 220, fit: BoxFit.contain),
          SizedBox(height: 16),
          Text('Filling hot water...', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        ]),
      ),
    );
  }
}
