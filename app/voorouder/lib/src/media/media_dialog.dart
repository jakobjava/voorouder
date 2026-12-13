/// A photo or scan, large, with who is where in it: marked by drawing a
/// box around a face and choosing who it is.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:voorouder_core/voorouder_core.dart';

import '../dialogs/pick_person.dart';
import '../look/theme.dart';
import '../session.dart';
import '../widgets.dart';
import '../words.dart';

/// Shows [mediaId], with [personId] the person it was opened from.
Future<void> mediaDialog(
  BuildContext context,
  TreeSession session,
  String mediaId, {
  String? personId,
}) => showDialog<void>(
  context: context,
  builder: (_) => SessionScope(
    session: session,
    child: _MediaDialog(mediaId: mediaId, personId: personId),
  ),
);

class _MediaDialog extends StatefulWidget {
  const _MediaDialog({required this.mediaId, this.personId});

  final String mediaId;
  final String? personId;

  @override
  State<_MediaDialog> createState() => _MediaDialogState();
}

class _MediaDialogState extends State<_MediaDialog> {
  Size? _size;
  bool _marking = false;
  Offset? _start;
  Offset? _end;

  @override
  void initState() {
    super.initState();
    unawaited(_measure());
  }

  Future<void> _measure() async {
    final session = SessionScope.read(context);
    final file = session.tree.get<Media>(widget.mediaId)?.file;
    if (file == null || !file.mimeType.startsWith('image/')) return;
    try {
      final bytes = await File(session.store.folder.filePath(file))
          .readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (mounted) {
        setState(
          () => _size = Size(
            frame.image.width.toDouble(),
            frame.image.height.toDouble(),
          ),
        );
      }
      frame.image.dispose();
    } on Object {
      // Not an image it can read: shown without boxes.
    }
  }

  Future<void> _mark(TreeSession session, Media media, Rect box) async {
    final person = await pickPersonDialog(
      context,
      session,
      title: 'Wie is dit',
    );
    if (person == null || !session.tree.contains(person.id)) return;
    final regions = <MediaRegion>[
      // The person's "somewhere on it" gives way to where.
      for (final r in media.regions)
        if (!(r.personId == person.id && r.width >= 1 && r.height >= 1)) r,
      MediaRegion(person.id, box.left, box.top, box.width, box.height),
    ];
    await session.save(<Record>[
      media.copyWith(regions: regions),
    ], label: 'aanwijzen op foto');
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final tree = session.tree;
    final t = Tones.of(context);
    final media = tree.get<Media>(widget.mediaId);
    if (media == null) return const SizedBox.shrink();
    final file = media.file;
    final image = file != null && file.mimeType.startsWith('image/');
    final whole = media.regions
        .where((r) => r.width >= 1 && r.height >= 1)
        .toList();
    final boxes = media.regions
        .where((r) => r.width < 1 || r.height < 1)
        .toList();
    final screen = MediaQuery.sizeOf(context);

    Widget picture() {
      final size = _size;
      if (!image || size == null) {
        return SizedBox(
          height: 300,
          child: Center(
            child: Quiet(
              file == null
                  ? 'Bestand niet gevonden.'
                  : (image
                        ? 'Laden…'
                        : 'Geen afbeelding: ${media.title ?? ''}'),
            ),
          ),
        );
      }
      return AspectRatio(
        aspectRatio: size.width / size.height,
        child: LayoutBuilder(
          builder: (context, c) {
            Offset rel(Offset p) => Offset(
              (p.dx / c.maxWidth).clamp(0, 1),
              (p.dy / c.maxHeight).clamp(0, 1),
            );
            final drawing = _start != null && _end != null
                ? Rect.fromPoints(_start!, _end!)
                : null;
            return MouseRegion(
              cursor: _marking ? SystemMouseCursors.precise : MouseCursor.defer,
              child: GestureDetector(
                onPanStart: _marking
                    ? (d) =>
                          setState(() => _start = _end = rel(d.localPosition))
                    : null,
                onPanUpdate: _marking
                    ? (d) => setState(() => _end = rel(d.localPosition))
                    : null,
                onPanEnd: _marking
                    ? (_) {
                        final r = drawing;
                        setState(() {
                          _start = _end = null;
                          _marking = false;
                        });
                        if (r != null && r.width > 0.01 && r.height > 0.01) {
                          unawaited(_mark(session, media, r));
                        }
                      }
                    : null,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Image.file(
                      File(session.store.folder.filePath(file)),
                      fit: BoxFit.fill,
                    ),
                    for (final r in boxes)
                      Positioned(
                        left: r.left * c.maxWidth,
                        top: r.top * c.maxHeight,
                        width: r.width * c.maxWidth,
                        height: r.height * c.maxHeight,
                        child: _Box(
                          label: displayName(tree.get<Person>(r.personId)),
                          highlight: r.personId == widget.personId,
                        ),
                      ),
                    if (drawing != null)
                      Positioned(
                        left: drawing.left * c.maxWidth,
                        top: drawing.top * c.maxHeight,
                        width: drawing.width * c.maxWidth,
                        height: drawing.height * c.maxHeight,
                        child: const _Box(label: '', highlight: true),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }

    final person = tree.get<Person>(widget.personId);
    return Dialog(
      insetPadding: const EdgeInsets.all(32),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: screen.width * 0.9,
          maxHeight: screen.height * 0.9,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Flexible(
                child: Center(child: SingleChildScrollView(child: picture())),
              ),
              const SizedBox(width: 20),
              SizedBox(
                width: 280,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      media.title ?? 'Zonder titel',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (media.date != null)
                      Text(media.date!.dutch, style: TextStyle(color: t.muted)),
                    if (media.description != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(media.description!),
                    ],
                    const SectionTitle('Op de foto'),
                    for (final r in <MediaRegion>[...boxes, ...whole])
                      if (tree.get<Person>(r.personId) case final p?)
                        Row(
                          children: <Widget>[
                            Icon(
                              r.width >= 1 && r.height >= 1
                                  ? Icons.image_outlined
                                  : Icons.crop_free,
                              size: 15,
                              color: t.muted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: LinkText(
                                displayName(p),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  session.select(p.id, section: Section.people);
                                },
                              ),
                            ),
                            IconButton(
                              tooltip: 'Weghalen',
                              icon: const Icon(Icons.close, size: 15),
                              onPressed: () => unawaited(
                                session.save(<Record>[
                                  media.copyWith(
                                    regions: <MediaRegion>[...media.regions]
                                      ..remove(r),
                                  ),
                                ], label: 'weghalen van foto'),
                              ),
                            ),
                          ],
                        ),
                    if (media.regions.isEmpty) const Quiet('Nog niemand.'),
                    const SizedBox(height: 8),
                    if (image && _size != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: AddButton(
                          _marking ? 'Trek een kader…' : 'Iemand aanwijzen',
                          icon: Icons.crop_free,
                          onPressed: () => setState(() => _marking = !_marking),
                        ),
                      ),
                    const Spacer(),
                    if (person != null &&
                        person.portraitId != media.id &&
                        image)
                      OutlinedButton(
                        onPressed: () => unawaited(
                          session.save(<Record>[
                            person.copyWith(portraitId: media.id),
                          ], label: 'portret'),
                        ),
                        child: Text('Portret van ${displayName(person)}'),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        TextButton(
                          onPressed: () async {
                            final ok = await confirm(
                              context,
                              title: 'Verwijderen',
                              text:
                                  '${media.title ?? 'Deze foto'} gaat naar de prullenbak van de stamboom.',
                            );
                            if (!ok) return;
                            final changed = <Record>[
                              for (final p in tree.people.where(
                                (p) => p.portraitId == media.id,
                              ))
                                p.copyWith(portraitId: null),
                            ];
                            if (await session.delete(changed, <String>[
                                  media.id,
                                ], label: 'foto') &&
                                context.mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                          child: const Text('Verwijderen'),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Sluiten'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.label, required this.highlight});

  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final colour = highlight ? t.accent : Colors.white;
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: colour, width: 2),
              borderRadius: BorderRadius.circular(3),
              boxShadow: const <BoxShadow>[
                BoxShadow(color: Color(0x55000000), blurRadius: 3),
              ],
            ),
          ),
        ),
        if (label.isNotEmpty)
          Positioned(
            left: 0,
            top: -22,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              color: colour,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: highlight ? Colors.white : Colors.black,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
