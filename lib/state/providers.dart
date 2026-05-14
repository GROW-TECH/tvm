import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../models/tea_item.dart';
import '../services/pi_service.dart';
import 'dart:collection';
import 'package:shared_preferences/shared_preferences.dart';

// change this to your Pi address
const String piBase = 'http://192.168.29.27:5000';

final piServiceProvider = Provider((ref) => PiService(baseUrl: piBase));

final teaListProvider = Provider<List<TeaItem>>((ref) {
  return [
    TeaItem(id: 'green_tea', title: 'Green Tea', price: 2.5, assetImage: 'assets/images/tea_green.png'),
    TeaItem(id: 'black_tea', title: 'Black Tea', price: 1.5, assetImage: 'assets/images/tea_black.png'),
    TeaItem(id: 'cardamon_tea', title: 'Cardamon Tea', price: 2.5, assetImage: 'assets/images/tea_cardamon.png'),
    TeaItem(id: 'ginger_tea', title: 'Ginger Tea', price: 2.5, assetImage: 'assets/images/tea_ginger.png'),
    TeaItem(id: 'lemon_tea', title: 'Lemon Tea', price: 2.0, assetImage: 'assets/images/tea_lemon.png'),
    TeaItem(id: 'masala_tea', title: 'Masala Tea', price: 2.5, assetImage: 'assets/images/tea_masala.png'),
  ];
});

/// Cart state: Map teaId -> qty
class CartNotifier extends StateNotifier<Map<String, int>> {
  CartNotifier(): super({});
  void add(String teaId) {
    final copy = Map<String,int>.from(state);
    copy[teaId] = (copy[teaId] ?? 0) + 1;
    state = copy;
  }
  void removeOne(String teaId) {
    final copy = Map<String,int>.from(state);
    if ((copy[teaId] ?? 0) > 1) {
      copy[teaId] = copy[teaId]! - 1;
    } else {
      copy.remove(teaId);
    }
    state = copy;
  }
  void removeAll(String teaId) {
    final copy = Map<String,int>.from(state);
    copy.remove(teaId);
    state = copy;
  }
  void clear() => state = {};
}
final cartProvider = StateNotifierProvider<CartNotifier, Map<String,int>>((ref) => CartNotifier());

/// Cup counts saved in SharedPreferences so they persist between runs
class CupManager {
  final SharedPreferences prefs;
  static const String prefix = 'cups_';
  CupManager(this.prefs);

  int get(String teaId) => prefs.getInt(prefix + teaId) ?? 20;
  Future<void> set(String teaId, int val) => prefs.setInt(prefix + teaId, val);
  Future<void> resetAll(List<String> teaIds) async {
    for (final t in teaIds) {
      await prefs.setInt(prefix + t, 20);
    }
  }
}

final cupManagerProvider = FutureProvider<CupManager>((ref) async {
  final sp = await SharedPreferences.getInstance();
  return CupManager(sp);
});
