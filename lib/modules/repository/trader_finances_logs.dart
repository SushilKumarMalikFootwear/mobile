import '../../config/constants/app_constants.dart';
import '../../utils/services/api_client.dart';

class TraderFinancesLogs {
  /// Returns null on success, otherwise the error message to show.
  Future<String?> _write(String path, Map<String, dynamic> body) async {
    try {
      final response = await ApiClient.post("${ApiUrls.baseUrl}/$path", body);
      if (response is Map && response['success'] == true) return null;
      if (response is Map && response['message'] != null) {
        return response['message'].toString();
      }
      return 'Something went wrong';
    } catch (e) {
      print("Error in $path: $e");
      return 'Unable to reach server';
    }
  }

  Future<String?> createLog(Map<String, dynamic> log) => _write('create_log', log);

  Future<String?> updateLog(Map<String, dynamic> log) => _write('update_log', log);

  Future<String?> deleteLog(String id) => _write('delete_log', {'_id': id});

  Future<List<Map<String, dynamic>>> getFilteredTraderFinanceLogs(
      Map<String, dynamic> filterMap) async {
    try {
      final response = await ApiClient.post(
        "${ApiUrls.baseUrl}/filtered_logs",
        filterMap,
      );

      final List<dynamic> documents = response;
      return documents.cast<Map<String, dynamic>>();
    } catch (e) {
      return [];
    }
  }

  Future<Map<String, int>> getTraderWisePendingPayments() async {
    try {
      final response = await ApiClient.get(
        "${ApiUrls.baseUrl}/trader_wise_pending_payment",
      );
      Map<String, int> res = {};
      response.forEach((key, value) {
        res.putIfAbsent(key, () => int.parse(value.toString()));
      });
      return res;
    } catch (e) {
      return {};
    }
  }
}
