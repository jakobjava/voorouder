/// A text field that suggests what is already in the tree.
library;

import 'package:flutter/material.dart';

import '../look/theme.dart';

/// A text field that offers [suggestions] for what is typed; what is
/// typed stays free text.
class SuggestField extends StatefulWidget {
  const SuggestField({
    super.key,
    required this.label,
    required this.controller,
    required this.suggestions,
    this.hint,
    this.helper,
  });

  final String label;
  final TextEditingController controller;

  /// The suggestions for the text typed, best first.
  final Iterable<String> Function(String text) suggestions;
  final String? hint;
  final String? helper;

  @override
  State<SuggestField> createState() => _SuggestFieldState();
}

class _SuggestFieldState extends State<SuggestField> {
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final hint = widget.hint;
    final helper = widget.helper;
    return RawAutocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focus,
      optionsBuilder: (value) => value.text.trim().isEmpty
          ? const <String>[]
          : widget.suggestions(value.text).take(8),
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
          TextField(
            controller: controller,
            focusNode: focusNode,
            onSubmitted: (_) => onSubmitted(),
            decoration: InputDecoration(
              labelText: label,
              hintText: hint,
              helperText: helper,
            ),
          ),
      optionsViewBuilder: (context, onSelected, options) {
        final t = Tones.of(context);
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: t.paper,
            elevation: 6,
            shape: RoundedRectangleBorder(
              borderRadius: AppTheme.radius,
              side: BorderSide(color: t.line),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260, maxWidth: 480),
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                shrinkWrap: true,
                children: <Widget>[
                  for (final o in options)
                    InkWell(
                      onTap: () => onSelected(o),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Text(o),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
