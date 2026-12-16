import 'package:flutter/material.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';

class SearchableDropdown extends StatefulWidget {
  final String hintText;
  final Future<List<String>> Function(String) onChange;
  final int? maxLength;
  final TextEditingController controller;
  final Function(String) onSelect;
  /// Optional second line under each suggestion, e.g. its stock.
  final Widget? Function(String)? subtitle;

  const SearchableDropdown({
    this.subtitle,
    super.key,
    required this.onSelect,
    required this.controller,
    this.maxLength,
    required this.onChange,
    required this.hintText,
  });

  @override
  State<SearchableDropdown> createState() => _SearchableDropdownState();
}

class _SearchableDropdownState extends State<SearchableDropdown> {
  @override
  Widget build(BuildContext context) {
    return TypeAheadField<String>(
      // The field types straight into our controller. (Copying the text across on
      // every rebuild reset the cursor, so the whole text got selected when the
      // suggestions arrived and the next letter replaced it.)
      controller: widget.controller,
      emptyBuilder:
          (context) => const Padding(
            padding: EdgeInsets.all(8.0),
            child: Text(
              'No Results Found!',
              style: TextStyle(color: Colors.grey),
            ),
          ),

      loadingBuilder:
          (context) => const Padding(
            padding: EdgeInsets.all(8.0),
            child: CircularProgressIndicator(strokeWidth: 2),
          ),

      // 🔥 This WILL now trigger correctly
      suggestionsCallback: (pattern) async {
        return await widget.onChange(pattern);
      },

      itemBuilder: (context, suggestion) {
        return ListTile(
          title: Text(suggestion),
          subtitle: widget.subtitle?.call(suggestion),
        );
      },

      onSelected: (suggestion) {
        widget.controller.text = suggestion;
        widget.onSelect(suggestion.trim());
        FocusScope.of(context).unfocus();
      },

      builder: (context, controller, focusNode) {
        return TextField(
          controller: controller,
          focusNode: focusNode,
          maxLength: widget.maxLength,
          decoration: InputDecoration(
            hintText: widget.hintText,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            border: const UnderlineInputBorder(),
          ),
        );
      },
    );
  }
}
