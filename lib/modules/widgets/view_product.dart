import 'package:flutter/material.dart';
import 'package:footwear/config/theme/app_theme.dart';
import 'package:footwear/config/constants/app_constants.dart';
import 'package:footwear/modules/widgets/add_product.dart';
import 'package:footwear/utils/widgets/custom_bottom_sheet.dart';
import 'package:footwear/utils/widgets/custom_checkbox.dart';

import 'products_filter.dart';
import '/modules/repository/product_repo.dart';
import '../models/product.dart';

class ViewProduct extends StatefulWidget {
  const ViewProduct({super.key});
  @override
  State<ViewProduct> createState() => _ViewProductState();
}

class _ViewProductState extends State<ViewProduct> {
  ProductRepository productRepo = ProductRepository();
  bool showImages = false;
  int page = 1;
  Map<String, String> filterMap = {'limit': '50'};

  late Product product;

  late Future getProducts;

  @override
  void initState() {
    super.initState();
    getProducts = productRepo.filterProducts({});
  }

  applyFilter(Map<String, String>? filterMap) {
    if (filterMap != null) {
      this.filterMap = filterMap;
    }
    page = 1;
    this.filterMap['page'] = page.toString();
    getProducts = productRepo.filterProducts(this.filterMap);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: getProducts,
      builder: ((BuildContext ctx, AsyncSnapshot<dynamic> snapshot) {
        ConnectionState state = snapshot.connectionState;
        if (state == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Some error in retrieving products'));
        } else {
          return RefreshIndicator(
            onRefresh: () {
              getProducts = productRepo.filterProducts(filterMap);
              setState(() {});
              return Future(() => null);
            },
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CustomCheckBox(
                      isSelected: showImages,
                      onClicked: (value) {
                        showImages = value;
                        setState(() {});
                      },
                      label: 'Images',
                    ),
                    const SizedBox(width: 15),
                    IconButton(
                      onPressed: () {
                        customBottomSheet(
                          context,
                          ProductsFilter(
                            applyFilter: applyFilter,
                            filterOptions: filterMap,
                          ),
                        );
                      },
                      icon: const Icon(Icons.filter_alt, size: 30),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () {
                        if (page > 1) {
                          page--;
                          filterMap['page'] = page.toString();
                          getProducts = productRepo.filterProducts(filterMap);
                          setState(() {});
                        }
                      },
                      icon: Icon(Icons.chevron_left),
                    ),
                    Text(page.toString()),
                    IconButton(
                      onPressed: () {
                        if (snapshot.data.length == 50) {
                          page++;
                          filterMap['page'] = page.toString();
                          getProducts = productRepo.filterProducts(filterMap);
                          setState(() {});
                        }
                      },
                      icon: Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                // Fills the remaining space so the last products aren't hidden.
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 16),
                    itemBuilder: (BuildContext ctx, int index) {
                      product = Product.fromJSON(snapshot.data[index]);
                      String sizeAtShop = '';
                      String sizeAtHome = '';
                      for (Map<String, dynamic> element
                          in product.pairs_in_stock) {
                        if (element['available_at'] == Constants.home &&
                            element['quantity'] > 0) {
                          sizeAtHome = '${sizeAtHome + element['size']},';
                        }
                        if (element['available_at'] == Constants.shop &&
                            element['quantity'] > 0) {
                          sizeAtShop = '$sizeAtShop${element['size']},';
                        }
                      }
                      if (sizeAtHome.isNotEmpty) {
                        sizeAtHome = sizeAtHome.substring(
                          0,
                          sizeAtHome.length - 1,
                        );
                      }
                      if (sizeAtShop.isNotEmpty) {
                        sizeAtShop = sizeAtShop.substring(
                          0,
                          sizeAtShop.length - 1,
                        );
                      }
                      return GestureDetector(
                        onTap: () {
                          final listRoute = ModalRoute.of(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (editContext) => Scaffold(
                                appBar: GlossyAppBar(
                                  title: const Text('Edit Product'),
                                ),
                                body: AddProduct(
                                  // After saving: back to the list, refreshed.
                                  () {
                                    if (editContext.mounted) {
                                      Navigator.popUntil(
                                        editContext,
                                        (route) => route == listRoute,
                                      );
                                    }
                                    applyFilter(filterMap);
                                  },
                                  () {},
                                  Constants.edit,
                                  Product.fromJSON(snapshot.data[index]),
                                ),
                              ),
                            ),
                          );
                        },
                        child: _ProductCard(
                          product: product,
                          showImage: showImages,
                          sizeAtShop: sizeAtShop,
                          sizeAtHome: sizeAtHome,
                        ),
                      );
                    },
                    itemCount: snapshot.data.length,
                  ),
                ),
              ],
            ),
          );
        }
      }),
    );
  }
}

/// One product in the list: photo, name, price, and sizes at each store.
class _ProductCard extends StatelessWidget {
  final Product product;
  final bool showImage;
  final String sizeAtShop;
  final String sizeAtHome;
  const _ProductCard({
    required this.product,
    required this.showImage,
    required this.sizeAtShop,
    required this.sizeAtHome,
  });

  @override
  Widget build(BuildContext context) {
    final noStock = sizeAtShop.isEmpty && sizeAtHome.isEmpty;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showImage) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  color: AppColors.blueSoft,
                  width: 108,
                  height: 124,
                  child: (product.URL1 ?? '').isEmpty
                      ? const Icon(
                          Icons.image_outlined,
                          color: AppColors.textMuted,
                        )
                      : Image.network(
                          product.URL1!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.broken_image_outlined,
                            color: AppColors.textMuted,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          product.article,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.text,
                          ),
                        ),
                      ),
                      Text(
                        '₹${product.sellingPrice}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.blue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${product.brandName} · ${product.color} · ${product.sizeRange}',
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _sizeRow('Shop', sizeAtShop, const Color(0xFF6A3FD1)),
                  const SizedBox(height: 4),
                  _sizeRow('Home', sizeAtHome, AppColors.blue),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (product.showOnWebsite)
                        _badge(Icons.public, 'On website', AppColors.success),
                      if (noStock)
                        _badge(
                          Icons.remove_shopping_cart_outlined,
                          'Out of stock',
                          AppColors.danger,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sizeRow(String label, String sizes, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          padding: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            sizes.isEmpty ? '—' : sizes.replaceAll(',', ', '),
            style: const TextStyle(fontSize: 13.5, color: AppColors.text),
          ),
        ),
      ],
    );
  }

  Widget _badge(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
