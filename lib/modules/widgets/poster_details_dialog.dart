import 'package:flutter/material.dart';

import '../models/website_poster.dart';
import '../repository/website_posters_repo.dart';

/// Asks for a poster's name and what it opens on the website.
/// Returns the fields to send to the backend, or null if cancelled.
Future<Map<String, dynamic>?> showPosterDetails(
  BuildContext context,
  WebsitePostersRepository repo, {
  WebsitePoster? poster,
}) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (_) => _PosterDetailsDialog(repo: repo, poster: poster),
  );
}

class _PosterDetailsDialog extends StatefulWidget {
  final WebsitePostersRepository repo;
  final WebsitePoster? poster;
  const _PosterDetailsDialog({required this.repo, this.poster});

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

  void _submit() {
    if (!formKey.currentState!.validate()) return;
    Navigator.pop(context, {
      'title': titleCtrl.text.trim(),
      'link_type': linkType,
      'link_value': switch (linkType) {
        'search' => searchCtrl.text.trim(),
        'category' || 'tag' => choice,
        _ => '',
      },
    });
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
