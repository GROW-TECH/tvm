// lib/views/screens/screen5_payment_done.dart
import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/pi_service.dart';
import 'screen6_peel_seal.dart';

class Screen5PaymentDone extends StatefulWidget {
  final String teaId;
  final int qty; // total cups remaining to process

  const Screen5PaymentDone({required this.teaId, required this.qty, Key? key}) : super(key: key);

  @override
  _Screen5PaymentDoneState createState() => _Screen5PaymentDoneState();
}

class _Screen5PaymentDoneState extends State<Screen5PaymentDone> {
  final PiService _pi = PiService(); // will call startCycleMultiple elsewhere if needed

  @override
  void initState() {
    super.initState();

    // We assume the QR/payment screen already enqueued the full qty on the Pi.
    // This screen simply shows the dispensing animation for 5 seconds, then moves to peel-seal.
    Future.delayed(const Duration(milliseconds: 250), () async {
      // optional: double-check Pi status (not required)
      try {
        // You can call _pi.getStatus() if you want and show status in UI (optional)
      } catch (_) {}
    });

    Future.delayed(const Duration(seconds: 5), () {
      final remaining = widget.qty - 1;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => Screen6PeelSeal(teaId: widget.teaId, remaining: remaining)),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          // cup dispensing animation GIF
          Image.asset(
            'assets/images/cup_dispense.gif',
            width: 240,
            height: 240,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 24),
          const Text('Dispensing your cup...', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.green)),
        ]),
      ),
    );
  }
}
