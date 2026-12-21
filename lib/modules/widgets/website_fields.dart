import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/theme/app_theme.dart';
import '../../utils/services/upload.dart';
import '../../utils/widgets/retry_image.dart';
import '../../utils/widgets/searchable_dropdown.dart';
import '../../utils/widgets/toast.dart';
import '../models/product.dart';
import '../models/website_settings.dart';
import '../repository/product_repo.dart';
import '../repository/website_settings_repo.dart';
import 'podium_preview.dart';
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
  WebsiteSettings? settings; // podiums and colours for website photos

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
    WebsiteSettingsRepository().get().then((s) {
      if (mounted) setState(() => settings = s);
    }, onError: (_) {});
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
    // Picked at full size; uploadPhoto shrinks it and keeps cut-outs
    // see-through, because the website draws the podium behind them.
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final onPodium = await _askPodium(bytes);
    if (onPodium == null || !mounted) return; // cancelled: nothing is uploaded
    setState(() => uploading = true);
    try {
      final url = await UploadDownload.uploadPhoto(file);
      p.websiteMedia.add({'type': 'image', 'url': url, if (!onPodium) 'podium': false});
    } catch (e) {
      if (mounted)
        createToast(e.toString().replaceFirst('Exception: ', ''), context);
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  /// Asks how the website should show a new photo, with a preview of both ways.
  /// True: on a podium, false: without one, null: cancelled.
  Future<bool?> _askPodium(Uint8List bytes) {
    final s = settings ?? WebsiteSettings(podiums: [], colors: []);
    final r = s.resolve(null, null, null);
    Widget option(BuildContext ctx, bool value, String label, Widget preview) => InkWell(
      onTap: () => Navigator.pop(ctx, value),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            preview,
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Show this photo on a podium?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  option(
                    ctx,
                    true,
                    'With podium',
                    PodiumPreview(
                      podium: r.podium,
                      color: r.color,
                      offset: r.offset,
                      shoe: Image.memory(bytes, fit: BoxFit.contain),
                      size: 120,
                    ),
                  ),
                  option(ctx, false, 'No podium', _plain(Image.memory(bytes, fit: BoxFit.contain), 120)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Tap one. You can change it later by tapping the photo.',
                style: TextStyle(color: Colors.grey[700], fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel'))],
      ),
    );
  }

  /// A photo without a podium.
  Widget _plain(Widget img, double size) =>
      Container(width: size, height: size, color: Colors.white, child: img);

  /// A website photo as the website shows it: on its podium, in its colour, at its
  /// height, or on its own when the podium is switched off.
  Widget _photo(Map<String, dynamic> m, double size) {
    final img = RetryingNetworkImage(m['url'] as String, fit: BoxFit.contain);
    if (m['type'] == 'video') {
      return Container(width: size, height: size, color: Colors.grey[300], child: const Icon(Icons.videocam));
    }
    if (m['podium'] == false) return _plain(img, size);
    final s = settings ?? WebsiteSettings(podiums: [], colors: []);
    final r = s.resolve(m['podium_id'] as String?, m['color_id'] as String?, (m['offset'] as num?)?.toDouble());
    return PodiumPreview(podium: r.podium, color: r.color, offset: r.offset, shoe: img, size: size);
  }

  /// Podium (or none), colour and shoe height of website photo [i].
  Future<void> _editPhoto(int i) async {
    if (p.websiteMedia[i]['type'] == 'video') return;
    final s = settings ?? WebsiteSettings(podiums: [], colors: []);
    final m = Map<String, dynamic>.from(p.websiteMedia[i]);
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          void set(String key, Object? value) =>
              setLocal(() => value == null ? m.remove(key) : m[key] = value);
          final r = s.resolve(m['podium_id'] as String?, m['color_id'] as String?, (m['offset'] as num?)?.toDouble());
          final onPodium = m['podium'] != false;
          final defaultPodium = s.defaultPodium;
          final defaultColour = s.defaultColor;
          return AlertDialog(
            title: const Text('Website photo'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(borderRadius: BorderRadius.circular(10), child: _photo(m, 240)),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show on a podium'),
                    value: onPodium,
                    onChanged: (v) => set('podium', v ? null : false),
                  ),
                  if (!onPodium)
                    const SizedBox.shrink()
                  else if (s.podiums.isEmpty)
                    Text(
                      'Podiums and colours are added in Website Settings (in the menu). Until then the website uses its cream cylinder.',
                      style: TextStyle(color: Colors.grey[700], fontSize: 12),
                    )
                  else ...[
                    DropdownButtonFormField<String>(
                      initialValue: s.podium(m['podium_id'] as String?) == null ? '' : m['podium_id'] as String,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Podium'),
                      items: [
                        DropdownMenuItem(value: '', child: Text('Default (${defaultPodium?.name})')),
                        for (final pod in s.podiums) DropdownMenuItem(value: pod.id, child: Text(pod.name)),
                      ],
                      onChanged: (v) => set('podium_id', v == '' ? null : v),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: m['color_id'] == WebsiteSettings.originalColors
                          ? WebsiteSettings.originalColors
                          : (s.color(m['color_id'] as String?) == null ? '' : m['color_id'] as String),
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Podium colour'),
                      items: [
                        DropdownMenuItem(
                          value: '',
                          child: Text('Default (${defaultColour?.name ?? "podium's own colours"})'),
                        ),
                        const DropdownMenuItem(
                          value: WebsiteSettings.originalColors,
                          child: Text("Podium's own colours"),
                        ),
                        for (final c in s.colors)
                          DropdownMenuItem(
                            value: c.id,
                            child: Row(
                              children: [
                                CircleAvatar(radius: 8, backgroundColor: c.color),
                                const SizedBox(width: 8),
                                Text(c.name),
                              ],
                            ),
                          ),
                      ],
                      onChanged: (v) => set('color_id', v == '' ? null : v),
                    ),
                  ],
                  if (onPodium) ...[
                    const SizedBox(height: 10),
                    HeightControl(
                      value: r.offset,
                      label: 'Shoe height',
                      onMove: (by) => set('offset', (r.offset + by).clamp(-40, 40).toDouble()),
                      onReset: m['offset'] == null ? null : () => set('offset', null),
                      resetLabel: "Podium's height",
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, m), child: const Text('Done')),
            ],
          );
        },
      ),
    );
    if (saved != null && mounted) setState(() => p.websiteMedia[i] = saved);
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
            'Shown on a podium or without one: you choose when you add the photo. Tap a photo to change it, or its podium, colour and height. The website shows them first, then the normal photos.',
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
                                GestureDetector(
                                  onTap: () => _editPhoto(i),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: Border.all(color: AppColors.border),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: _photo(p.websiteMedia[i], 90),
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
