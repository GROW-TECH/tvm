// lib/views/screens/screen4_qr.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/providers.dart';
import 'screen5_payment_done.dart';

class Screen4Qr extends ConsumerStatefulWidget {
  const Screen4Qr({Key? key}) : super(key: key);

  @override
  _Screen4QrState createState() => _Screen4QrState();
}

class _Screen4QrState extends ConsumerState<Screen4Qr> {
  Timer? _countdown;
  int _remaining = 180; // 3 minutes
  bool _scanning = false;
  late final MobileScannerController _cameraController;

  @override
  void initState() {
    super.initState();
    _cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );

    _countdown = Timer.periodic(Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _remaining--;
        if (_remaining <= 0) {
          _countdown?.cancel();
          ref.read(cartProvider.notifier).clear();
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      });
    });
  }

  @override
  void dispose() {
    _countdown?.cancel();
    _cameraController.dispose();
    super.dispose();
  }

  // Helper: parse dynamic value to int (qty). Defaults to 1.
  int _parseQty(dynamic v) {
    if (v == null) return 1;
    if (v is int) return v;
    if (v is double) return v.toInt();
    if (v is String) {
      final trimmed = v.trim();
      final parsed = int.tryParse(trimmed);
      if (parsed != null) return parsed;
      final d = double.tryParse(trimmed);
      if (d != null) return d.toInt();
      return 1;
    }
    try {
      // try to access numeric properties
      final dynamic dv = v;
      if (dv is num) return dv.toInt();
    } catch (e) {}
    return 1;
  }

  // Helper: extract id from a dynamic object (Map or model)
  String _extractIdFromItem(dynamic item) {
    if (item == null) return '';
    if (item is String) return item;
    if (item is Map) {
      return (item['teaId'] ?? item['id'] ?? item['key'] ?? item['tea'] ?? item['name'])?.toString() ?? '';
    }
    // try property access on custom object
    try {
      final dynamic it = item;
      final candidate = it.teaId ?? it.id ?? it.key ?? it.tea ?? it.name;
      return candidate?.toString() ?? '';
    } catch (e) {
      return '';
    }
  }

  // Normalize cart into List<{id, qty}>
  List<Map<String, dynamic>> _normalizeCart(dynamic cart) {
    final List<Map<String, dynamic>> out = [];

    if (cart == null) {
      return out;
    }

    // case: Map<String, int> or Map<String, Map>
    if (cart is Map) {
      try {
        // iterate entries
        cart.forEach((k, v) {
          final id = k.toString();
          int qty = 1;
          // If v is a number => that's qty
          if (v is int || v is double) {
            qty = _parseQty(v);
          } else if (v is Map) {
            qty = _parseQty(v['qty'] ?? v['quantity'] ?? v['count']);
          } else {
            // maybe v itself is qty string or a model
            qty = _parseQty(v);
          }
          out.add({'id': id, 'qty': qty});
        });
        return out;
      } catch (e) {
        // fallback continue
      }
    }

    // case: iterable (List/Set) of items
    if (cart is Iterable) {
      for (final item in cart) {
        if (item == null) continue;
        if (item is Map) {
          final id = _extractIdFromItem(item);
          final qty = _parseQty(item['qty'] ?? item['quantity'] ?? item['count'] ?? 1);
          out.add({'id': id.isEmpty ? '' : id, 'qty': qty});
        } else {
          // custom model or simple type
          final id = _extractIdFromItem(item);
          int qty = 1;
          try {
            final dynamic it = item;
            qty = _parseQty(it.qty ?? it.quantity ?? it.count ?? 1);
          } catch (e) {
            qty = 1;
          }
          out.add({'id': id.isEmpty ? '' : id, 'qty': qty});
        }
      }
      return out;
    }

    // fallback single item case
    final id = _extractIdFromItem(cart);
    if (id.isNotEmpty) out.add({'id': id, 'qty': 1});
    return out;
  }

  Future<void> _onQRCodeScanned(String code) async {
    if (_scanning) return;
    _scanning = true;

    try {
      if (code.isNotEmpty) {
        // Compute qty and teaId from cart and pass to next screen
        final cart = ref.read(cartProvider);
        final normalized = _normalizeCart(cart);

        int totalQty = 1;
        String firstTeaId = '';

        if (normalized.isNotEmpty) {
          totalQty = normalized.fold<int>(0, (prev, e) => prev + (_parseQty(e['qty'])));
          firstTeaId = (normalized.first['id']?.toString() ?? '');
        } else {
          // fallback: pick first from tea list provider if available
          final teas = ref.read(teaListProvider);
          if (teas is Iterable && teas.isNotEmpty) {
            try {
              final dynamic t0 = teas.first;
              final String tid = (t0 is Map) ? (t0['id']?.toString() ?? '') : (t0.id?.toString() ?? '');
              firstTeaId = tid.isNotEmpty ? tid : 'tea_1';
            } catch (e) {
              firstTeaId = 'tea_1';
            }
          } else {
            firstTeaId = 'tea_1';
          }
        }

        if (totalQty <= 0) totalQty = 1;
        if (firstTeaId.isEmpty) firstTeaId = 'tea_1';

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => Screen5PaymentDone(teaId: firstTeaId, qty: totalQty)),
        );
        return;
      }
    } catch (e) {
      print('QR handler error: $e');
    }

    // if we reached here, re-arm scanner
    await Future.delayed(Duration(milliseconds: 400));
    _scanning = false;
  }

  // Manual confirm pressed (I HAVE PAID)
  void _manualConfirm() {
    if (_scanning) return;
    _scanning = true;

    final cart = ref.read(cartProvider);
    final normalized = _normalizeCart(cart);

    int totalQty = 1;
    String firstTeaId = '';

    if (normalized.isNotEmpty) {
      totalQty = normalized.fold<int>(0, (prev, e) => prev + _parseQty(e['qty']));
      firstTeaId = (normalized.first['id']?.toString() ?? '');
    } else {
      final teas = ref.read(teaListProvider);
      if (teas is Iterable && teas.isNotEmpty) {
        try {
          final dynamic t0 = teas.first;
          final String tid = (t0 is Map) ? (t0['id']?.toString() ?? '') : (t0.id?.toString() ?? '');
          firstTeaId = tid.isNotEmpty ? tid : 'tea_1';
        } catch (e) {
          firstTeaId = 'tea_1';
        }
      } else {
        firstTeaId = 'tea_1';
      }
    }

    if (totalQty <= 0) totalQty = 1;
    if (firstTeaId.isEmpty) firstTeaId = 'tea_1';

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => Screen5PaymentDone(teaId: firstTeaId, qty: totalQty)),
    );
  }

  void _cancelOrderAndBack() {
    ref.read(cartProvider.notifier).clear();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final text = 'WIFI:T:WPA;S:YourSSID;P:YourPassword;;';

    return Scaffold(
      appBar: AppBar(
        title: Text('Scan QR to pay'),
        leading: BackButton(onPressed: () {
          ref.read(cartProvider.notifier).clear();
          Navigator.of(context).popUntil((route) => route.isFirst);
        }),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.transparent,
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              Expanded(child: SizedBox()),
              ElevatedButton(
                onPressed: _cancelOrderAndBack,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                ),
                child: Text('Cancel Order', style: TextStyle(color: Colors.white)),
              ),
              SizedBox(width: 12),
              ElevatedButton(
                onPressed: _manualConfirm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                ),
                child: Text('I HAVE PAID', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
      body: Padding(
        padding: EdgeInsets.all(18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  Text('Scan this QR with the kiosk camera to mark payment as done',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 16),
                  Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: QrImageView(data: text, size: 220),
                  ),
                  SizedBox(height: 12),
                  Text('QR Timeout: ${_remaining}s'),
                ],
              ),
            ),
            SizedBox(width: 18),
            Expanded(
              child: Column(
                children: [
                  Text('Scan using camera here'),
                  SizedBox(height: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: MobileScanner(
                        controller: _cameraController,
                        onDetect: (capture) {
                          final barcodes = capture.barcodes;
                          if (barcodes.isNotEmpty) {
                            final code = barcodes.first.rawValue ?? '';
                            if (code.isNotEmpty) _onQRCodeScanned(code);
                          }
                        },
                      ),
                    ),
                  ),
                  SizedBox(height: 12),
                  ElevatedButton(onPressed: _cancelOrderAndBack, style: ElevatedButton.styleFrom(backgroundColor: Colors.red), child: Text('Cancel Order')),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}
