import '../../config/constants/app_constants.dart';
import '../../utils/services/api_client.dart';
import '../models/trader_finances.dart';

class TraderFinancesRepository {
  Future<List<TraderFinance>> getData() async {
    var response =
        await ApiClient.get("${ApiUrls.baseUrl}/get_trader_finances");
    List<dynamic> data = response;
    return data.map((json) {
      return TraderFinance.fromJson(json);
    }).toList();
  }
}
