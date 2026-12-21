import '../../config/constants/app_constants.dart';
import '../../utils/services/api_client.dart';
import '../models/website_settings.dart';

class WebsiteSettingsRepository {
  /// Loaded once and shared by the product form (refreshed when settings are saved).
  static Future<WebsiteSettings>? _cached;

  Map _check(dynamic res) {
    if (res is Map && res['settings'] is Map) return res['settings'];
    final message = res is Map ? res['message'] : null;
    throw Exception(message ?? "Can't reach the server. Try again.");
  }

  Future<WebsiteSettings> _load() async =>
      WebsiteSettings.fromJSON(_check(await ApiClient.get(ApiUrls.websiteSettings)));

  Future<WebsiteSettings> get({bool fresh = false}) {
    if (fresh || _cached == null) {
      final loading = _load();
      _cached = loading;
      // A failed load is tried again next time.
      loading.then((_) {}, onError: (_) {
        if (identical(_cached, loading)) _cached = null;
      });
    }
    return _cached!;
  }

  /// The categories customers can see on the website.
  Future<List<String>> categories() async {
    final res = await ApiClient.get(ApiUrls.websiteFilters);
    if (res is Map && res['categories'] is List) return List<String>.from(res['categories']);
    throw Exception("Can't load the categories. Try again.");
  }

  /// Products on the website in [category], those with website photos first:
  /// {items: [card], page, pages}.
  Future<Map> products(String category, {String search = '', int page = 1}) async {
    final query = Uri(queryParameters: {
      'category': category,
      'photos': 'first',
      'limit': '30',
      'page': '$page',
      if (search.trim().isNotEmpty) 'q': search.trim(),
    }).query;
    final res = await ApiClient.get('${ApiUrls.publicProducts}?$query');
    if (res is Map && res['items'] is List) return res;
    throw Exception("Can't load the products. Try again.");
  }

  /// The footwear_id behind a website product card (one colour).
  Future<String> footwearIdOf(String cardId) async {
    final res = await ApiClient.get('${ApiUrls.publicProducts}/${Uri.encodeComponent(cardId)}');
    if (res is Map && res['product'] is Map) {
      for (final c in res['product']['colors'] as List) {
        final sizes = c['sizes'] as List;
        if (c['id'] == cardId && sizes.isNotEmpty) return sizes.first['sku'].toString();
      }
    }
    throw Exception("Can't open this product. Try again.");
  }

  /// Saves all settings; returns them as saved (new items get their real ids).
  Future<WebsiteSettings> save(WebsiteSettings settings) async {
    final saved = WebsiteSettings.fromJSON(_check(await ApiClient.post(ApiUrls.websiteSettings, settings.toJSON())));
    _cached = Future.value(saved);
    return saved;
  }
}
