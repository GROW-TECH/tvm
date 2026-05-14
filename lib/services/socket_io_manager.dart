// lib/services/socket_io_manager.dart
import 'dart:convert';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import '../config.dart';

typedef OrderPaidCallback = void Function(String orderId, Map<String, dynamic> payload);

class SocketIoManager {
  final String url;
  IO.Socket? _socket;
  OrderPaidCallback? onOrderPaid;

  SocketIoManager({String? base}) : url = (base ?? PI_BASE_URL);

  void connect() {
    if (_socket != null && _socket!.connected) return;
    _socket = IO.io(url, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      'forceNew': true,
    });
    _socket!.on('connect', (_) => print('SocketIO connected'));
    _socket!.on('disconnect', (_) => print('SocketIO disconnected'));
    _socket!.on('order_paid', (data) {
      try {
        if (data is Map) {
          final orderId = (data['order_id'] ?? '').toString();
          onOrderPaid?.call(orderId, Map<String, dynamic>.from(data));
        } else if (data is String) {
          final parsed = json.decode(data) as Map<String, dynamic>;
          final orderId = (parsed['order_id'] ?? '').toString();
          onOrderPaid?.call(orderId, parsed);
        }
      } catch (e) {
        print('SocketIO order_paid parse error: $e');
      }
    });
    _socket!.connect();
  }

  void disconnect() {
    try {
      _socket?.disconnect();
    } catch (_) {}
    _socket = null;
  }
}
