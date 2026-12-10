import 'package:footwear/config/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:footwear/modules/widgets/add_product.dart';

import '../../config/constants/app_constants.dart';
import '../../utils/widgets/toast.dart';
import '../models/product.dart';
import '../repository/product_repo.dart';

class ProductPreview extends StatefulWidget {
  final Product product;
  final String sizeAtHome;
  final String sizeAtShope;
  final Function refreshParent;

  const ProductPreview({
    super.key,
    required this.refreshParent,
    required this.product,
    required this.sizeAtHome,
    required this.sizeAtShope,
  });

  @override
  State<ProductPreview> createState() => _ProductPreviewState();
}

class _ProductPreviewState extends State<ProductPreview> {
  bool removing = false;

  bool get hasPhotos =>
      widget.product.currentPhotos.isNotEmpty ||
      widget.product.websiteMedia.isNotEmpty;

  Future<void> _removePhotos() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove all photos?'),
        content: Text(
          'All photos of ${widget.product.article} (${widget.product.color}), '
          'including its website photos, will be removed and deleted from '
          'storage to free space.\n\nThis cannot be undone. Use it for old '
          'stock you will not sell again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove photos'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => removing = true);
    try {
      final res = await ProductRepository().removePhotos(
        widget.product.footwear_id,
      );
      if (!mounted) return;
      setState(() {
        widget.product.URL1 = '';
        widget.product.URL2 = '';
        widget.product.websiteMedia = [];
      });
      final kept = (res['in_use'] ?? 0) as num;
      final failed = (res['failed'] ?? 0) as num;
      createToast(
        failed > 0
            ? 'Photos removed, but some files could not be deleted from storage'
            : kept > 0
            ? 'Photos removed. $kept still used by another product, kept.'
            : 'Photos removed',
        context,
      );
      widget.refreshParent();
    } catch (e) {
      if (mounted) {
        createToast(e.toString().replaceFirst('Exception: ', ''), context);
      }
    } finally {
      if (mounted) setState(() => removing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlossyAppBar(
        title: const Text('Preview Footwear'),
        actions: [
          if (hasPhotos)
            removing
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    tooltip: 'Remove photos',
                    icon: const Icon(Icons.hide_image_outlined),
                    onPressed: _removePhotos,
                  ),
          IconButton(
            tooltip: 'Edit product',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) {
                    return Scaffold(
                      appBar: GlossyAppBar(title: const Text('Edit Product')),
                      body: AddProduct(
                        () {
                          Navigator.pop(context);
                          Navigator.pop(context);
                          Navigator.pop(context);
                          widget.refreshParent();
                        },
                        () {},
                        Constants.edit,
                        widget.product,
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            //
            if (widget.product.currentPhotos.isEmpty)
              Container(
                height: 160,
                width: double.infinity,
                color: AppColors.blueSoft,
                alignment: Alignment.center,
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.image_not_supported_outlined, size: 40, color: AppColors.textMuted),
                    SizedBox(height: 6),
                    Text('No photos', style: TextStyle(color: AppColors.textMuted)),
                  ],
                ),
              ),
            for (final url in widget.product.currentPhotos)
              Image.network(
                url,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Icon(Icons.broken_image_outlined, color: AppColors.textMuted),
                ),
              ),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(15),
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 8,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Article name
                  Text(
                    widget.product.article,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Brand & Category
                  Text(
                    "Brand: ${widget.product.brandName}",
                    style: const TextStyle(fontSize: 16),
                  ),
                  Text(
                    "Category: ${widget.product.category}",
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 8),

                  // Price section
                  Row(
                    children: [
                      Text(
                        "₹${widget.product.sellingPrice}",
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        "₹${widget.product.mrp}",
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.grey,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Color & Size Range
                  Text(
                    "Color: ${widget.product.color}",
                    style: const TextStyle(fontSize: 16),
                  ),
                  Text(
                    "Size Range: ${widget.product.sizeRange}",
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 10),

                  // Shop sizes
                  if (widget.sizeAtShope.isNotEmpty) ...[
                    const Text(
                      "Available at Shop:",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Wrap(
                      spacing: 2,
                      children: widget.sizeAtShope
                          .split(',')
                          .map(
                            (s) => Chip(
                              label: Text(s),
                              backgroundColor: Colors.blue[50],
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 5),
                  ],

                  // Home sizes
                  if (widget.sizeAtHome.isNotEmpty) ...[
                    const Text(
                      "Available at Home:",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Wrap(
                      spacing: 2,
                      children: widget.sizeAtHome
                          .split(',')
                          .map(
                            (s) => Chip(
                              label: Text(s),
                              backgroundColor: Colors.green[50],
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
