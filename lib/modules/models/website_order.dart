class WebsiteOrderItem {
  final String footwearId;
  final String name;
  final String color;
  final String size;
  final int quantity;
  final num price;
  final String? image;

  WebsiteOrderItem.fromJSON(Map j)
      : footwearId = (j['footwear_id'] ?? '').toString(),
        name = (j['name'] ?? '').toString(),
        color = (j['color'] ?? '').toString(),
        size = (j['size'] ?? '').toString(),
        quantity = (j['quantity'] ?? 1) as int,
        price = (j['price'] ?? 0) as num,
        image = j['image']?.toString();
}

class WebsiteOrder {
  final String orderNo;
  String status; // NEW, CONFIRMED, DELIVERED, CANCELLED
  final String name;
  final String phone;
  final String? email;
  final String address;
  final String? note;
  final num total; // items only
  num? deliveryCharge; // set after the confirmation call; null = not decided yet
  final DateTime createdAt;
  final List<WebsiteOrderItem> items;

  static const statuses = ['NEW', 'CONFIRMED', 'DELIVERED', 'CANCELLED'];
  static const statusLabels = {
    'NEW': 'New',
    'CONFIRMED': 'Confirmed',
    'DELIVERED': 'Delivered',
    'CANCELLED': 'Cancelled',
  };

  WebsiteOrder.fromJSON(Map j)
      : orderNo = j['order_no'].toString(),
        status = j['status'].toString(),
        name = (j['customer']?['name'] ?? '').toString(),
        phone = (j['customer']?['phone'] ?? '').toString(),
        email = j['customer']?['email']?.toString(),
        address = [
          j['address']?['line1'],
          j['address']?['line2'],
          j['address']?['landmark'],
          j['address']?['city'],
          j['address']?['pincode'],
        ].where((p) => p != null && p.toString().trim().isNotEmpty).join(', '),
        note = j['note']?.toString(),
        total = (j['total'] ?? 0) as num,
        deliveryCharge = j['delivery_charge'] as num?,
        createdAt = DateTime.tryParse(j['createdAt']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
        items = ((j['items'] ?? []) as List).map((i) => WebsiteOrderItem.fromJSON(i as Map)).toList();

  int get pairs => items.fold(0, (n, i) => n + i.quantity);
  num get grandTotal => total + (deliveryCharge ?? 0);
}
