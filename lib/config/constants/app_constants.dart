import 'package:footwear/modules/models/product.dart';

abstract class Constants {
  static String home = 'HOME';
  static String shop = 'SHOP';
  static String cash = 'CASH';
  static String upi = 'UPI';
  static String pending = 'PENDING';
  static String paid = 'PAID';
  static String edit = 'EDIT';
  static String completed = 'COMPLETED';
  static String returned = 'RETURNED';
  static String delete = 'DELETE';
  static String create = 'CREATE';
  static Map<String, dynamic> basicHeaders = {'Accept': 'application/json'};
  static List<String> articleList = [];
  static List<String> vendorList = [];
  static List<String> categoryList = [];
  static List<String> articleWithColorList = [];
  static Map<String, Product> articleWithColorToProduct = {};
  static List<String> allSizeList = [
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '10',
    '11',
    '12',
    '13',
    '14',
    '15',
    '16',
    '17',
    '18',
    '19',
    '20',
    '21',
    '22',
    '23',
    '24',
    '25',
    '26',
    '27',
    '28',
    '29',
    '30',
    '31',
    '32',
    '33',
    '34',
    '35',
    '36',
    '37',
    '38',
    '39',
    '40',
    '41',
    '42',
    '43',
    '44',
    '45',
  ];
  static String soldAt = 'HOME';
  static DateTime invoiceDate = DateTime.now();
}

abstract class ApiUrls {
  static String baseUrl =
      'https://sushil-kumar-malik-footwear-backend.vercel.app';
  static String getConfigList = '$baseUrl/get_config_lists';
  static String addFootwear = '$baseUrl/add_footwear';
  static String updateFootwear = '$baseUrl/update_product';
  static String saveInvoice = '$baseUrl/saveInvoice';
  static String updateInvoice = '$baseUrl/updateInvoice';
  // Website
  static String groupKeys = '$baseUrl/get_all_group_keys';
  static String websiteTags = '$baseUrl/get_all_tags';
  static String websiteOrders = '$baseUrl/admin/orders';
  static String pushDevices = '$baseUrl/admin/push-devices';
  static String pushDeviceDelete = '$pushDevices/delete';
  static String adminProducts = '$baseUrl/admin/products';
  static String websitePosters = '$baseUrl/admin/posters';
  static String websiteFilters = '$baseUrl/public/filters';
  static String publicProducts = '$baseUrl/public/products';
  static String websiteSettings = '$baseUrl/admin/website-settings';
  static String uploadPresign = '$baseUrl/admin/uploads/presign';
  static String photoThumbs = '$baseUrl/admin/photo-thumbs';
}

abstract class RouteConstants {
  static String manageProducts = '/manage_products';
  static String invoices = '/invoices';
  static String traderFinances = '/trader_finances';
  static String salesReport = '/sales_report';
  static String monthlySales = '/monthly_sales';
  static String traderFinancesLogs = '/trader_finances_logs';
  static String salesInsights = '/sales_insights';
  static String websiteOrders = '/website_orders';
  static String websitePosters = '/website_posters';
  static String websiteSettings = '/website_settings';
  static String login = '/login';
}

abstract class AppBarTitle {
  static String manageProducts = "Manage Products";
  static String invoices = "Invoices";
  static String traderFinances = "Trader Finances";
  static String salesReport = "Sales Report";
  static String monthlySales = "Monthly Sales";
  static String traderFinancesLogs = "Trader Finances Logs";
  static String salesInsights = "Sales Insights";
  static String websiteOrders = "Website Orders";
  static String websitePosters = "Website Posters";
  static String websiteSettings = "Website Settings";
}
