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

  /// Saves all settings; returns them as saved (new items get their real ids).
  Future<WebsiteSettings> save(WebsiteSettings settings) async {
    final saved = WebsiteSettings.fromJSON(_check(await ApiClient.post(ApiUrls.websiteSettings, settings.toJSON())));
    _cached = Future.value(saved);
    return saved;
  }
}
