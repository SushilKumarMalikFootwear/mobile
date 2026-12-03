import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/theme/app_theme.dart';
import '../models/website_poster.dart';
import '../repository/website_posters_repo.dart';

/// What was chosen in the dialog.
typedef PosterDetails = ({
  Map<String, dynamic> fields, // title and link, ready for the backend
  XFile? mainFile, // new main image (editing only), not uploaded yet
  XFile? phoneFile, // new phone image, not uploaded yet
  bool removePhoneImage,
});

Future<XFile?> pickPosterImage(ImagePicker picker) => picker.pickImage(
  source: ImageSource.gallery,
  imageQuality: 85,
  maxWidth: 2000,
);

/// Asks for a poster's name, what it opens on the website and an optional
/// phone image. Returns null if cancelled.
Future<PosterDetails?> showPosterDetails(
  BuildContext context,
  WebsitePostersRepository repo,
  ImagePicker picker, {
  WebsitePoster? poster,
}) {
  return showDialog<PosterDetails>(
    context: context,
    builder: (_) => 
        _PosterDetailsDialog(repo: repo, picker: picker, poster: poster),
  );
}

class _PosterDetailsDialog extends StatefulWidget {
  final WebsitePostersRepository repo;
  final ImagePicker picker;
  final WebsitePoster? poster;
  const _PosterDetailsDialog({
    required this.repo,
    required this.picker,
    this.poster,
  });

  @override
  State<_PosterDetailsDialog> createState() => _PosterDetailsDialogState();
}

class _PosterDetailsDialogState extends State<_PosterDetailsDialog> {
  final formKey = GlobalKey<FormState>();
  late final titleCtrl = TextEditingController(text: widget.poster?.title);
  late final searchCtrl = TextEditingController(
    text: widget.poster?.linkType == 'search' ? widget.poster!.linkValue : '',
  );
  late String linkType = widget.poster?.linkType ?? 'all';
  late String? choice = widget.poster?.linkValue; // chosen category or tag
  List<String> categories = [];
  List<String> tags = [];
  String? optionsError;
  late String? savedPhoneImage = widget.poster?.phoneImage;
  XFile? mainFile;
  Uint8List? mainPreview;
  XFile? phoneFile;
  Uint8List? phonePreview;

  @override
  void initState() {
    super.initState();
    widget.repo
        .linkOptions()
        .then((o) {
          if (!mounted) return;
          setState(() {
            categories = o.categories;
            tags = o.tags;
          });
        })
        .catchError((_) {
          if (!mounted) return;
          setState(
            () => optionsError = 'Could not load the list. Close and try again.',
          );
        });
  }

  @override
  void dispose() {
    titleCtrl.dispose();
    searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickMainImage() async {
    final file = await pickPosterImage(widget.picker);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      mainFile = file;
      mainPreview = bytes;
    });
  }

  Future<void> _pickPhoneImage() async {
    final file = await pickPosterImage(widget.picker);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      phoneFile = file;
      phonePreview = bytes;
    });
  }

  void _removePhoneImage() => setState(() {
    phoneFile = null;
    phonePreview = null;
    savedPhoneImage = null;
  });

  /// A small preview of a newly picked image, or else of the saved one.
  Widget _preview(Uint8List? picked, String? saved) => Padding(
    padding: const EdgeInsets.only(right: 12),
    child: SizedBox(
      width: 64,
      height: 80,
      child: picked != null
          ? Image.memory(picked, fit: BoxFit.contain)
          : Image.network(
              saved!,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
            ),
    ),
  );

  Widget _mainImage() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Main image', style: TextStyle(fontWeight: FontWeight.w500)),
      const Text(
        'Shown on computers. Best shape: 3:1, like 2400 × 800.',
        style: TextStyle(color: AppColors.textMuted, fontSize: 12),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          _preview(mainPreview, widget.poster!.image),
          Flexible(
            child: OutlinedButton.icon(
              onPressed: _pickMainImage,
              icon: const Icon(Icons.computer, size: 18),
              label: const Text('Change'),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _phoneImage() {
    final hasImage = phonePreview != null || savedPhoneImage != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Phone image (optional)',
          style: TextStyle(fontWeight: FontWeight.w500),
        ),
        const Text(
          'Shown on phones instead of the main one. Best shape: 4:5, like Instagram.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            if (hasImage)
              _preview(phonePreview, savedPhoneImage),
            Flexible(
              child: OutlinedButton.icon(
                onPressed: _pickPhoneImage,
                icon: const Icon(Icons.smartphone, size: 18),
                label: Text(hasImage ? 'Change' : 'Add phone image'),
              ),
            ),
            if (hasImage)
              IconButton(
                onPressed: _removePhoneImage,
                icon: const Icon(Icons.close),
                tooltip: 'Remove phone image',
              ),
          ],
        ),
      ],
    );
  }

  void _submit() {
    if (!formKey.currentState!.validate()) return;
    final PosterDetails details = (
      fields: {
        'title': titleCtrl.text.trim(),
        'link_type': linkType,
        'link_value': switch (linkType) {
          'search' => searchCtrl.text.trim(),
          'category' || 'tag' => choice,
          _ => '',
        },
      },
      mainFile: mainFile,
      phoneFile: phoneFile,
      removePhoneImage:
          widget.poster?.phoneImage != null && savedPhoneImage == null,
    );
    Navigator.pop(context, details);
  }

  @override
  Widget build(BuildContext context) {
    final options = linkType == 'category' ? categories : tags;
    return AlertDialog(
      title: Text(widget.poster == null ? 'New poster' : 'Edit poster'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 6),
                TextFormField(
                  controller: titleCtrl,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Poster name',
                    hintText: 'e.g. Kats Star-8 kids shoes',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Enter a short name' : null,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: linkType,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'When a customer taps it, open',
                  ),
                  items: [
                    for (final e in WebsitePoster.linkLabels.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() {
                    linkType = v!;
                    choice = null;
                  }),
                ),
                const SizedBox(height: 14),
                if (linkType == 'search')
                  TextFormField(
                    controller: searchCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Search for',
                      hintText: 'e.g. star 8',
                    ),
                    validator: (v) => (v ?? '').trim().isEmpty
                        ? 'Enter a brand or article'
                        : null,
                  ),
                if (linkType == 'category' || linkType == 'tag')
                  DropdownButtonFormField<String>(
                    // New key: start again when the type changes or the list arrives.
                    key: ValueKey('$linkType ${options.length}'),
                    initialValue: options.contains(choice) ? choice : null,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: linkType == 'category' ? 'Category' : 'Tag',
                      helperText: optionsError,
                    ),
                    items: [
                      for (final o in options)
                        DropdownMenuItem(value: o, child: Text(o)),
                    ],
                    onChanged: (v) => choice = v,
                    validator: (v) => v == null ? 'Choose one' : null,
                  ),
                const SizedBox(height: 16),
                if (widget.poster != null) ...[
                  _mainImage(),
                  const SizedBox(height: 16),
                ],
                _phoneImage(),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
