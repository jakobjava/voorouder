/// Light, dark, or as the system is: chosen from a button.
library;

import 'package:flutter/material.dart';
import 'package:voorouder_store/voorouder_store.dart' show Appearance;

import '../session.dart';

class AppearanceButton extends StatelessWidget {
  const AppearanceButton({super.key, required this.app});

  final AppState app;

  static String label(Appearance a) => switch (a) {
    Appearance.system => 'Zoals het systeem',
    Appearance.light => 'Licht',
    Appearance.dark => 'Donker',
  };

  static IconData icon(Appearance a) => switch (a) {
    Appearance.system => Icons.brightness_auto_outlined,
    Appearance.light => Icons.light_mode_outlined,
    Appearance.dark => Icons.dark_mode_outlined,
  };

  @override
  Widget build(BuildContext context) => PopupMenuButton<Appearance>(
    tooltip: 'Weergave: ${label(app.appearance).toLowerCase()}',
    icon: Icon(icon(app.appearance), size: 18),
    initialValue: app.appearance,
    onSelected: app.setAppearance,
    itemBuilder: (_) => <PopupMenuEntry<Appearance>>[
      for (final a in Appearance.values)
        PopupMenuItem<Appearance>(
          value: a,
          child: Row(
            children: <Widget>[
              Icon(icon(a), size: 18),
              const SizedBox(width: 10),
              Text(label(a)),
            ],
          ),
        ),
    ],
  );
}
