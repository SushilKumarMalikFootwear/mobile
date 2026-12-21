import '../../config/constants/app_constants.dart';
import '../../utils/services/api_client.dart';
import '../models/website_order.dart';

class WebsiteOrdersPage {
  final List<WebsiteOrder> orders;
  final int total;
  final Map<String, int> byStatus;
  WebsiteOrdersPage(this.orders, this.total, this.byStatus);
}

class WebsiteOrdersRepository {
  Future<WebsiteOrdersPage> list({String? status, String? search, int page = 1, int limit = 30}) async {
    final params = <String, String>{'page': '$page', 'limit': '$limit'};
    if (status != null) params['status'] = status;
    if (search != null && search.trim().isNotEmpty) params['q'] = search.trim();
    final url = Uri.parse(ApiUrls.websiteOrders).replace(queryParameters: params).toString();
    final res = await ApiClient.get(url);
    if (res is! Map || res['orders'] == null) {
      throw Exception(res is Map ? (res['message'] ?? 'Could not load orders.') : "Can't reach the server.");
    }
    final orders = (res['orders'] as List).map((o) => WebsiteOrder.fromJSON(o as Map)).toList();
    final counts = <String, int>{};
    (res['by_status'] as Map? ?? {}).forEach((k, v) => counts[k.toString()] = (v as num).toInt());
    return WebsiteOrdersPage(orders, (res['total'] as num).toInt(), counts);
  }

  /// [charge] null clears it (not decided yet).
  Future<num?> setDeliveryCharge(String orderNo, int? charge) async {
    final res = await ApiClient.post(
      '${ApiUrls.websiteOrders}/${Uri.encodeComponent(orderNo)}/delivery',
      {'delivery_charge': charge ?? ''},
    );
    if (res is! Map || res['order'] == null) {
      throw Exception(res is Map ? (res['message'] ?? 'Could not save the delivery charge.') : "Can't reach the server.");
    }
    return res['order']['delivery_charge'] as num?;
  }

  Future<void> updateStatus(String orderNo, String status, {String? note}) async {
    final res = await ApiClient.post(
      '${ApiUrls.websiteOrders}/${Uri.encodeComponent(orderNo)}/status',
      {'status': status, if (note != null && note.isNotEmpty) 'note': note},
    );
    if (res is! Map || res['order'] == null) {
      throw Exception(res is Map ? (res['message'] ?? 'Could not update the order.') : "Can't reach the server.");
    }
  }
}
