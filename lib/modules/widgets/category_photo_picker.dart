import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/theme/app_theme.dart';
import '../../utils/widgets/retry_image.dart';
import '../../utils/widgets/toast.dart';
import '../models/website_settings.dart';
import '../repository/website_settings_repo.dart';
import 'podium_preview.dart';

/// A product photo as the website sends it: [podium] is {svg, color, offset}, or
/// false for a photo without one.
class CatalogPhoto extends StatelessWidget {
  final String? image;
  final dynamic podium;
  final double size;
  const CatalogPhoto({super.key, required this.image, required this.podium, required this.size});

  @override
  Widget build(BuildContext context) {
    if (image == null) {
      return Container(
        width: size,
        height: size,
        color: Colors.grey[200],
        child: const Icon(Icons.image_outlined, color: Colors.grey),
      );
    }
    final p = podium;
    if (p is! Map) {
      return SizedBox(width: size, height: size, child: RetryingNetworkImage(image!, fit: BoxFit.cover));
    }
    return PodiumPreview(
      podium: p['svg'] == null ? null : Podium(id: '', name: '', url: p['svg'].toString()),
      color: p['color'] == null ? null : hexToColor(p['color'].toString()),
      offset: (p['offset'] as num?)?.toDouble() ?? 0,
      shoe: RetryingNetworkImage(image!, fit: BoxFit.contain),
      size: size,
    );
  }
}

/// Lets the owner pick the product whose photo stands for [category].
/// Pops with the product's footwear_id.
class CategoryPhotoPicker extends StatefulWidget {
  final String category;
  const CategoryPhotoPicker({super.key, required this.category});

  @override
  State<CategoryPhotoPicker> createState() => _CategoryPhotoPickerState();
}

class _CategoryPhotoPickerState extends State<CategoryPhotoPicker> {
  final repo = WebsiteSettingsRepository();
  final searchCtrl = TextEditingController();
  Timer? typing;
  List items = [];
  int page = 0, pages = 1;
  int request = 0; // answers to an older search are ignored
  bool loading = false, opening = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load(fresh: true);
  }

  @override
  void dispose() {
    typing?.cancel();
    searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool fresh = false}) async {
    final id = ++request;
    setState(() {
      loading = true;
      error = null;
      if (fresh) {
        items = [];
        page = 0;
        pages = 1;
      }
    });
    try {
      final res = await repo.products(widget.category, search: searchCtrl.text, page: page + 1);
      if (!mounted || id != request) return;
      setState(() {
        items = [...items, ...res['items'] as List];
        page = res['page'] as int;
        pages = res['pages'] as int;
      });
    } catch (e) {
      if (!mounted || id != request) return;
      setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    }
    if (mounted && id == request) setState(() => loading = false);
  }

  Future<void> _pick(Map card) async {
    if (opening) return;
    setState(() => opening = true);
    try {
      final id = await repo.footwearIdOf(card['id'].toString());
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (!mounted) return;
      setState(() => opening = false);
      createToast(e.toString().replaceFirst('Exception: ', ''), context);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: GlossyAppBar(title: Text('Photo for ${widget.category}')),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: TextField(
              controller: searchCtrl,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search brand, article or colour'),
              onChanged: (_) {
                typing?.cancel();
                typing = Timer(const Duration(milliseconds: 400), () => _load(fresh: true));
              },
            ),
          ),
          if (opening) const LinearProgressIndicator(),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  sliver: SliverGrid.builder(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 170,
                      mainAxisExtent: 200,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, i) => _tile(items[i] as Map),
                  ),
                ),
                SliverToBoxAdapter(child: _end()),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _tile(Map card) {
    final colour = (card['colors'] as List).first as Map;
    return InkWell(
      onTap: () => _pick(card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) => ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CatalogPhoto(image: colour['image'] as String?, podium: colour['podium'], size: box.biggest.shortestSide),
              ),
            ),
          ),
          Text(card['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(colour['color'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ],
      ),
    );
  }

  Widget _end() => Padding(
    padding: const EdgeInsets.all(20),
    child: Center(
      child: loading
          ? const CircularProgressIndicator()
          : error != null
          ? Column(
              children: [
                Text(error!, textAlign: TextAlign.center),
                TextButton(onPressed: _load, child: const Text('Try again')),
              ],
            )
          : page < pages
          ? OutlinedButton(onPressed: _load, child: const Text('Show more'))
          : Text(items.isEmpty ? 'No products found.' : ''),
    ),
  );
}
