import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';

class CustomDropDown extends StatefulWidget {
  const CustomDropDown({
    super.key,
    required this.value,
    required this.hint,
    required this.onChange,
    required this.items,
  });
  final String hint;
  final String? value;
  final Function onChange;
  final List<String> items;

  @override
  State<CustomDropDown> createState() => _CustomDropDownState();
}

class _CustomDropDownState extends State<CustomDropDown> {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: DropdownButtonFormField2(
        value: widget.value,
        hint: Text(widget.hint),
        // Border, fill and colours come from the app theme.
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(vertical: 10),
        ),
        dropdownStyleData: DropdownStyleData(
          maxHeight: 360,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        isExpanded: true,
        items: widget.items
            .map(
              (item) =>
                  DropdownMenuItem<String>(value: item, child: Text(item)),
            )
            .toList(),
        onChanged: (value) {
          widget.onChange(value!);
        },
      ),
    );
  }
}
