import '../../config/constants/app_constants.dart';
import '../../modules/models/product.dart';
import '../../modules/repository/product_repo.dart';

/// Loads the lists the app needs (categories, vendors, articles, products).
/// Runs after login, because the backend requires the admin login for these.
abstract class Startup {
  static Future<void> loadAppData() async {
    final productRepo = ProductRepository();
    final configList = await productRepo.getConfigLists();
    Constants.categoryList = configList['categoryList']!;
    Constants.vendorList = configList['vendorList']!;
    Constants.articleList = await productRepo.getAllArticles();
    // Product list for invoice search loads in the background.
    productRepo.getAllProducts().then((value) {
      Constants.articleWithColorList.clear();
      Constants.articleWithColorToProduct.clear();
      List temp = value['footwears'];
      for (final e in temp) {
        Product product = Product.fromJSON(e);
        String articleWithColor = "${product.article} : ${product.color}";
        Constants.articleWithColorList.add(articleWithColor);
        Constants.articleWithColorToProduct.putIfAbsent(articleWithColor, () => product);
      }
    });
  }
}
