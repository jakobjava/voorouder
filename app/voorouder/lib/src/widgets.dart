/// Small pieces the pages share.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:voorouder_core/voorouder_core.dart';

import 'edits.dart';
import 'look/theme.dart';
import 'session.dart';
import 'words.dart';

/// A section's heading, with what can be done in it on the right.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.actions = const <Widget>[]});

  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 6),
      child: Row(
        children: <Widget>[
          Text(
            text.toUpperCase(),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: t.muted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Divider(color: t.line)),
          ...actions,
        ],
      ),
    );
  }
}

/// A small button of words and an icon, for adding things in a section.
class AddButton extends StatelessWidget {
  const AddButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon = Icons.add,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onPressed,
    icon: Icon(icon, size: 16),
    label: Text(label, style: const TextStyle(fontSize: 13)),
  );
}

/// Words that act when clicked, as a link.
class LinkText extends StatelessWidget {
  const LinkText(this.text, {super.key, required this.onTap, this.style});

  final String text;
  final VoidCallback onTap;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Text(
          text,
          style: (style ?? const TextStyle()).copyWith(color: t.accent),
        ),
      ),
    );
  }
}

/// A person in a line: their name and years, clicked to go to them.
class PersonLine extends StatelessWidget {
  const PersonLine(
    this.person, {
    super.key,
    required this.onTap,
    this.prefix,
    this.trailing,
  });

  final Person person;
  final VoidCallback onTap;

  /// What they are, before the name: "Vader", "Partner".
  final String? prefix;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final span = lifeSpan(person);
    return InkWell(
      onTap: onTap,
      borderRadius: AppTheme.radius,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
        child: Row(
          children: <Widget>[
            if (prefix != null)
              SizedBox(
                width: 110,
                child: Text(
                  prefix!,
                  style: TextStyle(color: t.muted, fontSize: 13),
                ),
              ),
            SexMark(person.sex),
            const SizedBox(width: 8),
            Expanded(
              child: Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      displayName(person),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.accent,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (span.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 8),
                    Text(span, style: TextStyle(color: t.muted, fontSize: 13)),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// A small dot in the colour of a person's sex.
class SexMark extends StatelessWidget {
  const SexMark(this.sex, {super.key, this.size = 9});

  final Sex sex;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final colour = switch (sex) {
      Sex.male => const Color(0xFF5B7FA6),
      Sex.female => const Color(0xFFB06A78),
      Sex.unknown => t.faint,
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
    );
  }
}

/// Muted words where there is nothing yet.
class Quiet extends StatelessWidget {
  const Quiet(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
    child: Text(
      text,
      style: TextStyle(
        color: Tones.of(context).faint,
        fontStyle: FontStyle.italic,
      ),
    ),
  );
}

/// A form in a dialog: a title, fields, and Opslaan, Annuleren and perhaps
/// Verwijderen. Enter in a field saves, Escape cancels.
class FormDialog extends StatelessWidget {
  const FormDialog({
    super.key,
    required this.title,
    required this.children,
    required this.onSave,
    this.onDelete,
    this.saveLabel = 'Opslaan',
    this.width = 520,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback? onSave;
  final VoidCallback? onDelete;
  final String saveLabel;
  final double width;

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.enter, control: true): () =>
            onSave?.call(),
      },
      child: AlertDialog(
        title: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        content: SizedBox(
          width: width,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final c in children)
                  Padding(padding: const EdgeInsets.only(bottom: 12), child: c),
              ],
            ),
          ),
        ),
        actions: <Widget>[
          if (onDelete != null) ...<Widget>[
            TextButton(onPressed: onDelete, child: const Text('Verwijderen')),
            const SizedBox(width: 24),
          ],
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuleren'),
          ),
          FilledButton(onPressed: onSave, child: Text(saveLabel)),
        ],
      ),
    );
  }
}

/// A text field with its label above it.
class Field extends StatelessWidget {
  const Field({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.helper,
    this.lines = 1,
    this.autofocus = false,
    this.onSubmitted,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? helper;
  final int lines;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    minLines: lines,
    maxLines: lines == 1 ? 1 : lines + 6,
    onSubmitted: onSubmitted,
    onChanged: onChanged,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
    ),
  );
}

/// A choice of one of [values], with its label above it.
class Choice<T> extends StatelessWidget {
  const Choice({
    super.key,
    required this.label,
    required this.value,
    required this.values,
    required this.text,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> values;
  final String Function(T) text;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: <DropdownMenuItem<T>>[
      for (final v in values)
        DropdownMenuItem<T>(
          value: v,
          child: Text(text(v), overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
  );
}

/// Asks whether to go on with something that cannot be undone here.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String text,
  String yes = 'Verwijderen',
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SizedBox(width: 420, child: Text(text)),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Annuleren'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return answer ?? false;
}

/// A search field.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.focusNode,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    focusNode: focusNode,
    autofocus: autofocus,
    onChanged: onChanged,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Icons.search, size: 18),
      prefixIconConstraints: const BoxConstraints(minWidth: 34),
    ),
  );
}

/// A search field that makes the person found the one chosen.
class PersonSearchField extends StatelessWidget {
  const PersonSearchField({super.key, required this.session});

  final TreeSession session;

  @override
  Widget build(BuildContext context) => Autocomplete<Person>(
    displayStringForOption: displayName,
    optionsBuilder: (v) => v.text.trim().isEmpty
        ? const <Person>[]
        : searchPeople(session.tree, v.text, limit: 8),
    onSelected: (p) => session.select(p.id),
    fieldViewBuilder: (context, controller, focus, submit) => TextField(
      controller: controller,
      focusNode: focus,
      onSubmitted: (_) => submit(),
      decoration: const InputDecoration(
        hintText: 'Ga naar persoon',
        prefixIcon: Icon(Icons.search, size: 18),
        prefixIconConstraints: BoxConstraints(minWidth: 34),
      ),
    ),
  );
}
