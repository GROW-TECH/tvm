import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class QRPaymentScreen extends StatefulWidget {
  final String teaId;
  const QRPaymentScreen({super.key, required this.teaId});

  @override
  State<QRPaymentScreen> createState() => _QRPaymentScreenState();
}

class _QRPaymentScreenState extends State<QRPaymentScreen> {
  bool _loading = false;
  String _status = 'Ready to dispense';

  Future<void> _startCycle() async {
    setState(() {
      _loading = true;
      _status = 'Sending request to Pi...';
    });

    try {
      final url = Uri.parse('http://192.168.29.27:5000/start_cycle');
      final body = jsonEncode({'tea': widget.teaId});

      debugPrint('→ POST $url $body');
      final resp = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: body,
      );

      debugPrint('← Response ${resp.statusCode}: ${resp.body}');
      if (resp.statusCode == 200) {
        setState(() => _status = 'Cycle started successfully ✅');
      } else {
        setState(() => _status = 'Error: ${resp.statusCode} ${resp.body}');
      }
    } catch (e) {
      setState(() => _status = 'Network error: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Demo Dispense')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Tea selected: ${widget.teaId}',
                style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 30),
            ElevatedButton(
              onPressed: _loading ? null : _startCycle,
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(16)),
              child: Text(_loading ? 'Sending...' : 'Dispense Now'),
            ),
            const SizedBox(height: 30),
            Text(_status,
                style: const TextStyle(fontSize: 16, color: Colors.black54)),
          ],
        ),
      ),
    );
  }
}
