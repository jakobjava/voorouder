import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:url_launcher/url_launcher.dart';

import '../look/theme.dart';

/// Render the dossier's Markdown locally. Remote images are never fetched
/// when opening research notes.
class DossierNotes extends StatefulWidget {
  const DossierNotes(this.text, {super.key});

  final String text;

  @override
  State<DossierNotes> createState() => _DossierNotesState();
}

class _DossierNotesState extends State<DossierNotes> {
  late List<md.Node> _blocks;
  final _links = <Uri, TapGestureRecognizer>{};

  @override
  void initState() {
    super.initState();
    _parse();
  }

  @override
  void didUpdateWidget(DossierNotes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.text != oldWidget.text) _parse();
  }

  void _parse() {
    _clearLinks();
    _blocks = md.Document(encodeHtml: false).parse(widget.text);
  }

  void _clearLinks() {
    for (final tap in _links.values) {
      tap.dispose();
    }
    _links.clear();
  }

  @override
  void dispose() {
    _clearLinks();
    super.dispose();
  }

  TextSpan _span(md.Node node, Tones tones, [TapGestureRecognizer? tap]) {
    if (node is! md.Element) {
      return TextSpan(text: node.textContent, recognizer: tap);
    }
    final children = node.children ?? const <md.Node>[];
    if (node.tag == 'br') return const TextSpan(text: '\n');
    if (node.tag == 'img') return TextSpan(text: node.attributes['alt']);
    if (node.tag == 'a') {
      final uri = Uri.tryParse(node.attributes['href'] ?? '');
      if (uri != null &&
          {'http', 'https'}.contains(uri.scheme) &&
          uri.host.isNotEmpty) {
        tap = _links.putIfAbsent(
          uri,
          () => TapGestureRecognizer()..onTap = () => unawaited(launchUrl(uri)),
        );
      }
    }
    if (node.tag == 'ul' || node.tag == 'ol') {
      final start = int.tryParse(node.attributes['start'] ?? '') ?? 1;
      return TextSpan(
        children: [
          for (final (i, item) in children.indexed) ...[
            if (i > 0) const TextSpan(text: '\n'),
            TextSpan(text: node.tag == 'ul' ? '•  ' : '${start + i}. '),
            _span(item, tones),
          ],
        ],
      );
    }
    final style = switch (node.tag) {
      'h1' => const TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
      'h2' => const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      'h3' ||
      'h4' ||
      'h5' ||
      'h6' ||
      'strong' => const TextStyle(fontWeight: FontWeight.w600),
      'em' || 'blockquote' => const TextStyle(fontStyle: FontStyle.italic),
      'code' => TextStyle(
        fontFamily: 'monospace',
        backgroundColor: tones.panel,
      ),
      'a' when tap != null => TextStyle(
        color: tones.accent,
        decoration: TextDecoration.underline,
      ),
      _ => null,
    };
    return TextSpan(
      style: style,
      children: [for (final child in children) _span(child, tones, tap)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tones = Tones.of(context);
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final node in _blocks)
            if (node is md.Element && node.tag == 'hr')
              const Divider(height: 24)
            else
              Padding(
                padding: EdgeInsets.only(
                  top: node is md.Element && node.tag.startsWith('h') ? 16 : 6,
                ),
                child: Text.rich(
                  _span(node, tones),
                  style: const TextStyle(height: 1.45),
                ),
              ),
        ],
      ),
    );
  }
}
