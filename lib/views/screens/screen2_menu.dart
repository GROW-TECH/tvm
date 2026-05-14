// lib/views/screens/screen2_menu.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/providers.dart';
import 'screen3_count_confirm.dart'; // <- relative import (important)

class Screen2Menu extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teas = ref.watch(teaListProvider);
    final cart = ref.watch(cartProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('Brew & Bites', style: TextStyle(color: Colors.orange)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: BackButton(onPressed: () => Navigator.pop(context)),
        centerTitle: true,
      ),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: GridView.builder(
                itemCount: teas.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 18,
                  crossAxisSpacing: 18,
                  childAspectRatio: 0.8,
                ),
                itemBuilder: (_, idx) {
                  final t = teas[idx];
                  final qty = cart[t.id] ?? 0;
                  return GestureDetector(
                    onTap: () {
                      ref.read(cartProvider.notifier).add(t.id);
                    },
                    child: Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 8,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(t.assetImage, height: 64),
                          SizedBox(height: 8),
                          Text(t.title, style: TextStyle(fontWeight: FontWeight.bold)),
                          SizedBox(height: 6),
                          Text('\$${t.price.toStringAsFixed(2)}', style: TextStyle(color: Colors.green[700])),
                          if (qty > 0) ...[
                            SizedBox(height: 8),
                            Text('Qty: $qty', style: TextStyle(color: Colors.orange[800], fontWeight: FontWeight.bold)),
                          ]
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(width: 18),
            Expanded(
              flex: 2,
              child: Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(color: Color(0xFFDFF6FB), borderRadius: BorderRadius.circular(14)),
                child: Column(
                  children: [
                    Text('Your Cart', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    Divider(),
                    Expanded(
                      child: ListView(
                        children: ref.watch(cartProvider).entries.map((e) {
                          final t = teas.firstWhere((x) => x.id == e.key);
                          return ListTile(
                            title: Text(t.title),
                            subtitle: Text('Qty: ${e.value}'),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(icon: Icon(Icons.remove_circle, color: Colors.red), onPressed: () => ref.read(cartProvider.notifier).removeOne(e.key)),
                              IconButton(icon: Icon(Icons.add_circle, color: Colors.green), onPressed: () => ref.read(cartProvider.notifier).add(e.key)),
                              IconButton(icon: Icon(Icons.delete_forever, color: Colors.grey), onPressed: () => ref.read(cartProvider.notifier).removeAll(e.key)),
                            ]),
                          );
                        }).toList(),
                      ),
                    ),
                    Divider(),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text('Total:', style: TextStyle(fontWeight: FontWeight.bold)),
                      Text('\$${_total(ref).toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.bold)),
                    ]),
                    SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: ref.read(cartProvider).isEmpty ? null : () {
                        Navigator.push(context, MaterialPageRoute(builder: (_) => Screen3CountConfirm()));
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green[700], padding: EdgeInsets.symmetric(vertical: 14)),
                      child: Center(child: Text('Proceed to Payment', style: TextStyle(fontSize: 16, color: Colors.white))),
                    )
                  ],
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  double _total(WidgetRef ref) {
    final teas = ref.read(teaListProvider);
    final cart = ref.read(cartProvider);
    double sum = 0.0;
    cart.forEach((k, v) {
      final t = teas.firstWhere((x) => x.id == k);
      sum += t.price * v;
    });
    return sum;
  }
}
