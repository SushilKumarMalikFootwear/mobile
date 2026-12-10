class Product {
  String footwear_id = '';
  late String brandName;
  late String article;
  late String mrp;
  late String sellingPrice;
  late String costPrice;
  late String category;
  late String color;
  String? URL1;
  String? URL2;
  String? rating;
  late String sizeRange;
  late String description;
  late String vendor;
  late List<String> label;
  List pairs_in_stock = [];
  bool outOfStock = false;
  bool updated = false;
  String sizeDescription = 'M';

  // ---- Customer website ----
  bool showOnWebsite = false;
  String groupKey = '';
  String websitePrice = ''; // empty = use selling price
  List<Map<String, String>> websiteMedia = []; // [{type: image|video, url}]
  List<String> tags = [];

  Product();
  Product.fromJSON(Map product) {
    sizeDescription = product['size_description'] ?? 'M';
    rating = product['rating'].toString();
    vendor = product['vendor'] ?? '';
    footwear_id = product['footwear_id'];
    brandName = product['brand'];
    article = product['article'];
    mrp = product['mrp'].toString();
    sellingPrice = product['selling_price'].toString();
    costPrice = product['cost_price'].toString();
    category = product['category'];
    // A product can have no photos (old stock whose photos were removed).
    final List photos = product['newImages'] ?? [];
    URL1 = photos.isNotEmpty ? (photos[0] ?? '').toString() : '';
    URL2 = photos.length >= 2 ? (photos[1] ?? '').toString() : '';
    color = product['color'];
    sizeRange = product['size_range'];
    pairs_in_stock = product['pairs_in_stock'];
    description = product['description'];
    outOfStock = product['out_of_stock'];
    updated = product['updated'] ?? false;
    List temp = product['label'] ?? [];
    label = temp.map((e) => e.toString()).toList();

    showOnWebsite = product['show_on_website'] == true;
    groupKey = (product['group_key'] ?? '').toString();
    websitePrice = product['website_price'] == null ? '' : product['website_price'].toString();
    List media = product['website_media'] ?? [];
    websiteMedia = media
        .whereType<Map>()
        .map((m) => {'type': (m['type'] ?? 'image').toString(), 'url': (m['url'] ?? '').toString()})
        .where((m) => m['url']!.isNotEmpty)
        .toList();
    List tagList = product['tags'] ?? [];
    tags = tagList.map((e) => e.toString()).toList();
  }

  /// The current (internal) photos, without empty slots.
  List<String> get currentPhotos =>
      [URL1, URL2].whereType<String>().where((u) => u.trim().isNotEmpty).toList();

  Map<String, dynamic> toJSON() {
    return {
      "vendor": vendor,
      "brand": brandName,
      "article": article,
      "mrp": mrp,
      "selling_price": sellingPrice,
      "cost_price": costPrice,
      "category": category,
      "color": color,
      "pairs_in_stock": pairs_in_stock,
      "size_range": sizeRange,
      "description": description,
      "images": currentPhotos,
      "newImages": currentPhotos,
      'footwear_id': footwear_id,
      'out_of_stock': outOfStock,
      'label': label,
      'rating': rating,
      'updated': updated,
      'size_description': sizeDescription,
      'show_on_website': showOnWebsite,
      'group_key': groupKey.trim(),
      'website_price': websitePrice.trim(),
      'website_media': websiteMedia,
      'tags': tags,
    };
  }
}
