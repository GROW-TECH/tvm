import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/providers.dart';
import '../../services/pi_service.dart';
import 'screen4_qr.dart';

class Screen3CountConfirm extends ConsumerStatefulWidget {
  @override
  _Screen3CountConfirmState createState() => _Screen3CountConfirmState();
}

class _Screen3CountConfirmState extends ConsumerState<Screen3CountConfirm> {
  Map<String, int> counts = {};
  String temp = 'N/A';
  Timer? _autoNext;

  @override
  void initState() {
    super.initState();
    _loadCounts();
    _fetchStatus();
    // show this screen for 7 seconds and auto proceed
    _autoNext = Timer(Duration(seconds: 7), () {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => Screen4Qr()));
    });
  }

  @override
  void dispose() {
    _autoNext?.cancel();
    super.dispose();
  }

  Future<void> _loadCounts() async {
    final cupMgr = await ref.read(cupManagerProvider.future);
    final teas = ref.read(teaListProvider);
    final Map<String,int> m = {};
    for (var t in teas) m[t.id] = cupMgr.get(t.id);
    setState(() => counts = m);
  }

  Future<void> _fetchStatus() async {
    final pi = ref.read(piServiceProvider);
    final s = await pi.getStatus();
    setState(() {
      if (s != null && s['temp_c'] != null) temp = s['temp_c'].toString();
      else temp = 'N/A';
    });
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final teas = ref.read(teaListProvider);

    return WillPopScope(
      onWillPop: () async { Navigator.pop(context); return false; },
      child: Scaffold(
        appBar: AppBar(title: Text('Confirm & Status'), backgroundColor: Colors.transparent, leading: BackButton()),
        body: Padding(
          padding: EdgeInsets.all(18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('No. of Cups (per tea)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    SizedBox(height: 8),
                    Expanded(
                      child: ListView(
                        children: teas.map((t) {
                          final c = counts[t.id] ?? 20;
                          return ListTile(
                            leading: Image.asset(t.assetImage, height: 36),
                            title: Text(t.title),
                            trailing: Text('$c'),
                          );
                        }).toList(),
                      ),
                    ),
                    Divider(),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text('Water Temp: ', style: TextStyle(fontWeight: FontWeight.bold)),
                      Text(temp),
                    ])
                  ],
                ),
              ),
              SizedBox(width: 18),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(color: Color(0xFFDFF6FB), borderRadius: BorderRadius.circular(12)),
                  padding: EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Text('Cart', style: TextStyle(fontWeight: FontWeight.bold)),
                      Divider(),
                      Expanded(
                        child: ListView(
                          children: cart.entries.map((e) {
                            final t = teas.firstWhere((x) => x.id == e.key);
                            return ListTile(
                              title: Text('${t.title} x${e.value}'),
                              trailing: Text('\$${(t.price * e.value).toStringAsFixed(2)}'),
                            );
                          }).toList(),
                        ),
                      ),
                      ElevatedButton(onPressed: () {
                        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => Screen4Qr()));
                      }, child: Text('Proceed to Payment'))
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
