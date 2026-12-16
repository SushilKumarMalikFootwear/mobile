import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/theme/app_theme.dart';
import '../../utils/services/upload.dart';
import '../../utils/widgets/searchable_dropdown.dart';
import '../../utils/widgets/toast.dart';
import '../models/product.dart';
import '../repository/product_repo.dart';
import 'select_label.dart';

/// "Website" section of the product form: what customers see on the website.
/// Edits `product` directly; the form saves it with the rest of the product.
class WebsiteFields extends StatefulWidget {
  final Product product;

  /// Current selling price typed in the form, shown as the default website price.
  final String Function() sellingPrice;
  const WebsiteFields({
    super.key,
    required this.product,
    required this.sellingPrice,
  });

  @override
  State<WebsiteFields> createState() => _WebsiteFieldsState();
}

class _WebsiteFieldsState extends State<WebsiteFields> {
  static const maxMedia = 10;
  final repo = ProductRepository();
  final picker = ImagePicker();
  final groupKeyCtrl = TextEditingController();
  final priceCtrl = TextEditingController();
  List<String>? groupKeys;
  List<String> tagOptions = [];
  bool uploading = false;

  Product get p => widget.product;

  @override
  void initState() {
    super.initState();
    groupKeyCtrl.text = p.groupKey;
    priceCtrl.text = p.websitePrice;
    groupKeyCtrl.addListener(() => p.groupKey = groupKeyCtrl.text);
    repo.getWebsiteTags().then((t) {
      if (mounted) setState(() => tagOptions = t);
    });
  }

  @override
  void dispose() {
    groupKeyCtrl.dispose();
    priceCtrl.dispose();
    super.dispose();
  }

  Future<List<String>> _suggestGroupKeys(String typed) async {
    groupKeys ??= await repo.getGroupKeys();
    final q = typed.trim().toLowerCase();
    final all = groupKeys!;
    if (q.isEmpty) return all.take(30).toList();
    return all.where((k) => k.toLowerCase().contains(q)).take(30).toList();
  }

  Future<void> _addPhoto() async {
    if (uploading) return;
    if (p.websiteMedia.length >= maxMedia) {
      createToast('Up to $maxMedia website photos per product.', context);
      return;
    }
    // Uploaded exactly as picked: PNG cut-outs must keep their transparency,
    // because the website draws the podium behind them.
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    setState(() => uploading = true);
    try {
      final url = await UploadDownload.uploadFile(file);
      p.websiteMedia.add({'type': 'image', 'url': url});
    } catch (e) {
      if (mounted)
        createToast(e.toString().replaceFirst('Exception: ', ''), context);
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  /// Moves the photo at [from] one place left (-1) or right (+1).
  void _movePhoto(int from, int step) {
    final to = from + step;
    if (to < 0 || to >= p.websiteMedia.length) return;
    setState(() {
      final item = p.websiteMedia.removeAt(from);
      p.websiteMedia.insert(to, item);
    });
  }

  Widget _arrow(IconData icon, VoidCallback? onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(6),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Icon(
        icon,
        size: 20,
        color: onTap == null ? Colors.grey[350] : AppColors.text,
      ),
    ),
  );

  void _editTags() {
    final options = {...tagOptions, ...p.tags}.toList();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SelectLabel(
          options: options,
          selectedValues: p.tags,
          onSelectionChanged: (list) =>
              setState(() => p.tags = List.from(list)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selling = widget.sellingPrice().trim();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: AppColors.gloss,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.storefront_outlined,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'Website',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Show on website'),
            subtitle: Text(
              p.showOnWebsite
                  ? 'Customers can see and order this'
                  : 'Hidden from customers',
            ),
            value: p.showOnWebsite,
            onChanged: (v) => setState(() => p.showOnWebsite = v),
          ),
          if (p.showOnWebsite &&
              p.websiteMedia.isEmpty &&
              p.currentPhotos.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'This product has no photos. Add website photos below, or customers will see "Photo coming soon".',
                style: TextStyle(color: Colors.orange[900], fontSize: 13),
              ),
            ),

          const SizedBox(height: 4),
          const Text(
            'Group key',
            style: TextStyle(fontWeight: FontWeight.w500),
          ),
          SearchableDropdown(
            controller: groupKeyCtrl,
            hintText: 'e.g. Sparx SM-123 (same key = one product online)',
            onChange: _suggestGroupKeys,
            onSelect: (v) => setState(() => p.groupKey = v),
          ),
          Text(
            'Use the same key for other colours and size ranges of this article. Leave empty if it has none.',
            style: TextStyle(color: Colors.grey[700], fontSize: 12),
          ),

          const SizedBox(height: 14),
          TextField(
            controller: priceCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (v) => p.websitePrice = v,
            decoration: InputDecoration(
              labelText: 'Website price',
              hintText: selling.isEmpty
                  ? 'Empty = selling price'
                  : 'Empty = selling price (₹$selling)',
              helperText: 'Leave empty to use the selling price',
              prefixText: '₹ ',
            ),
          ),

          const SizedBox(height: 14),
          Row(
            children: [
              const Text('Tags', style: TextStyle(fontWeight: FontWeight.w500)),
              const Spacer(),
              TextButton.icon(
                onPressed: _editTags,
                icon: const Icon(Icons.edit, size: 18),
                label: const Text('Choose tags'),
              ),
            ],
          ),
          if (p.tags.isEmpty)
            Text(
              'No tags. "New arrival" and "Top selling" are added automatically.',
              style: TextStyle(color: Colors.grey[700], fontSize: 12),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: p.tags
                  .map(
                    (t) => Chip(
                      label: Text(t),
                      onDeleted: () => setState(() => p.tags.remove(t)),
                    ),
                  )
                  .toList(),
            ),

          const SizedBox(height: 14),
          Text(
            'Website photos (${p.websiteMedia.length}/$maxMedia)',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          Text(
            'Cut-out PNGs, shown on a podium. The website shows them first, then the normal photos.',
            style: TextStyle(color: Colors.grey[700], fontSize: 12),
          ),
          const SizedBox(height: 6),
          if (p.websiteMedia.isNotEmpty)
            SizedBox(
              height: 124,
              child: ReorderableListView(
                scrollDirection: Axis.horizontal,
                // Our own drag area (the whole photo) and arrows instead of
                // Flutter's small handle, which is easy to miss.
                buildDefaultDragHandles: false,
                onReorderItem: (from, to) {
                  setState(() {
                    final item = p.websiteMedia.removeAt(from);
                    p.websiteMedia.insert(to, item);
                  });
                },
                children: [
                  for (int i = 0; i < p.websiteMedia.length; i++)
                    Padding(
                      key: ValueKey(p.websiteMedia[i]['url']),
                      padding: const EdgeInsets.only(right: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ReorderableDelayedDragStartListener(
                            index: i,
                            child: Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    p.websiteMedia[i]['url']!,
                                    width: 90,
                                    height: 90,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 90,
                                      height: 90,
                                      color: Colors.grey[300],
                                      child: const Icon(Icons.broken_image),
                                    ),
                                  ),
                                ),
                                if (i == 0)
                                  Positioned(
                                    left: 4,
                                    bottom: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 1,
                                      ),
                                      color: Colors.black54,
                                      child: const Text(
                                        'Main',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  right: 0,
                                  top: 0,
                                  child: InkWell(
                                    onTap: () => setState(
                                      () => p.websiteMedia.removeAt(i),
                                    ),
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (p.websiteMedia.length > 1)
                            SizedBox(
                              width: 90,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _arrow(
                                    Icons.chevron_left,
                                    i == 0 ? null : () => _movePhoto(i, -1),
                                  ),
                                  _arrow(
                                    Icons.chevron_right,
                                    i == p.websiteMedia.length - 1
                                        ? null
                                        : () => _movePhoto(i, 1),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (p.websiteMedia.length > 1)
            Text(
              'Use the arrows, or hold a photo and drag it, to change the order. The first photo is the main one.',
              style: TextStyle(color: Colors.grey[700], fontSize: 12),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              OutlinedButton.icon(
                onPressed: uploading ? null : _addPhoto,
                icon: uploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_photo_alternate),
                label: Text(uploading ? 'Uploading…' : 'Add photo'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
