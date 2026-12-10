import 'package:footwear/utils/services/api_client.dart';
import '../../config/constants/app_constants.dart';
import '../models/product.dart';

class ProductRepository {
  Future<Map<String, List<String>>> getConfigLists() async {
    Map<String, dynamic> temp = {};
    temp = await ApiClient.get(ApiUrls.getConfigList);
    List list = temp['categoryList'];
    List<String> categoryList = list.map((e) => e.toString()).toList();
    list = temp['vendorList'];
    List<String> vendorList = list.map((e) => e.toString()).toList();
    Map<String, List<String>> configLists = {
      'categoryList': categoryList,
      'vendorList': vendorList
    };
    return configLists;
  }

  add(Map<String, dynamic> product) async {
    var response = await ApiClient.post(ApiUrls.addFootwear, product);
    return response;
  }

  update(Map<String, dynamic> product) async {
    var response = await ApiClient.post(ApiUrls.updateFootwear, product);
    return response;
  }

  getAllProducts() async {
    var response = await ApiClient.get("${ApiUrls.baseUrl}/view_all_footwears");
    return response;
  }

  filterProducts(Map<String, String> filterMap) async {
    var response  = await ApiClient.post("${ApiUrls.baseUrl}/filter_footwears", filterMap);
    return response['footwears'];
  }

  /// Removes all photos of a product and deletes them from storage when nothing
  /// else uses them. Returns the server's counts (removed, deleted, ...).
  Future<Map> removePhotos(String footwearId) async {
    final res = await ApiClient.post(
      '${ApiUrls.adminProducts}/${Uri.encodeComponent(footwearId)}/remove-photos',
      {},
    );
    if (res is! Map || res['removed'] == null) {
      throw Exception(res is Map ? (res['message'] ?? 'Could not remove the photos.') : "Can't reach the server.");
    }
    return res;
  }

  Future<Product?> getProductById(String footwearId) async {
    var response = await ApiClient.get(
        "${ApiUrls.baseUrl}/view_by_footwear_id?footwear_id=$footwearId");
    if (response is Map && response['footwear'] != null) {
      return Product.fromJSON(response['footwear'][0]);
    } else {
      return null;
    }
  }

  Future<List<String>> getAllArticles() async {
    var response = await ApiClient.get("${ApiUrls.baseUrl}/get_all_articles");
    List temp = response['articles'][0]['uniqueArticles'];
    List<String> articleList = temp.map((e) => e.toString()).toList();
    return articleList;
  }

  Future<List<String>> getAllLables() async {
    var response = await ApiClient.get("${ApiUrls.baseUrl}/get_all_labels");
    List temp = response['labels'][0]['uniqueLables'];
    Set<String> labelList = {};
    for (List item in temp) {
      for (String e in item) {
        labelList.add(e.toString());
      }
    }
    return labelList.toList();
  }

  /// Group keys already used, for suggestions in the product form.
  Future<List<String>> getGroupKeys() async {
    var response = await ApiClient.get(ApiUrls.groupKeys);
    List temp = response is Map ? (response['group_keys'] ?? []) : [];
    return temp.map((e) => e.toString()).toList();
  }

  /// Website tags (defaults + any already used).
  Future<List<String>> getWebsiteTags() async {
    var response = await ApiClient.get(ApiUrls.websiteTags);
    List temp = response is Map ? (response['tags'] ?? []) : [];
    return temp.map((e) => e.toString()).toList();
  }
}
