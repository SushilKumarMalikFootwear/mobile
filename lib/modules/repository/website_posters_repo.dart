import '../../config/constants/app_constants.dart';
import '../../utils/services/api_client.dart';
import '../models/website_poster.dart';

class WebsitePostersRepository {
  /// Returns the response if it has [key]; otherwise throws the server's message.
  Map _check(dynamic res, String key) {
    if (res is Map && res[key] != null) return res;
    final message = res is Map ? res['message'] : null;
    throw Exception(message ?? "Can't reach the server. Try again.");
  }

  Future<List<WebsitePoster>> list() async {
    final res = _check(await ApiClient.get(ApiUrls.websitePosters), 'posters');
    return (res['posters'] as List)
        .map((p) => WebsitePoster.fromJSON(p as Map))
        .toList();
  }

  /// What a poster can open: the website's own categories and tags.
  Future<({List<String> categories, List<String> tags})> linkOptions() async {
    final res = _check(await ApiClient.get(ApiUrls.websiteFilters), 'categories');
    return (
      categories: List<String>.from(res['categories']),
      tags: List<String>.from(res['tags'] ?? []),
    );
  }

  Future<void> add(Map<String, dynamic> poster) async =>
      _check(await ApiClient.post(ApiUrls.websitePosters, poster), 'poster');

  Future<void> update(String id, Map<String, dynamic> changes) async => _check(
    await ApiClient.post('${ApiUrls.websitePosters}/$id', changes),
    'poster',
  );

  Future<void> delete(String id) async => _check(
    await ApiClient.post('${ApiUrls.websitePosters}/$id/delete', {}),
    'deleted',
  );

  Future<void> reorder(List<String> ids) async => _check(
    await ApiClient.post('${ApiUrls.websitePosters}/order', {'ids': ids}),
    'posters',
  );
}
