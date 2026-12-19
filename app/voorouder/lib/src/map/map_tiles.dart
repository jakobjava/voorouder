/// The map's background: OpenStreetMap's own map, quietened to the app's
/// tones — mostly grey, light or dark as the app is — and kept on this
/// computer once fetched.
///
/// OpenStreetMap's tile servers allow an app like this one, used by one
/// person at a time, when it says who it is, keeps what it fetched, and
/// says whose map it is.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import '../look/theme.dart';

class MapTiles extends StatefulWidget {
  const MapTiles({super.key, this.cache});

  final MapCachingProvider? cache;

  @override
  State<MapTiles> createState() => _MapTilesState();

  /// Where tiles are kept: `$XDG_CACHE_HOME/voorouder/tiles`, at most
  /// 300 MB of them.
  static final _cache = BuiltInMapCachingProvider.getOrCreateInstance(
    cacheDirectory: _cacheDirectory(),
    maxCacheSize: 300 * 1000 * 1000,
  );

  static String _cacheDirectory() {
    final env = Platform.environment;
    final cache =
        env['XDG_CACHE_HOME'] ??
        p.join(env['HOME'] ?? Directory.systemTemp.path, '.cache');
    return p.join(cache, 'voorouder', 'tiles');
  }

  static const List<double> _luminance = <double>[0.2126, 0.7152, 0.0722];

  /// A quarter of the colour kept, and a fifth of the paper mixed in.
  static List<double> _lightMatrix(Color paper) {
    const keep = 0.25;
    const strength = 0.8;
    final tint = <double>[paper.r, paper.g, paper.b];
    return <double>[
      for (var c = 0; c < 3; c++) ...<double>[
        for (var i = 0; i < 3; i++)
          strength * ((1 - keep) * _luminance[i] + (i == c ? keep : 0)),
        0,
        (1 - strength) * tint[c] * 255,
      ],
      0,
      0,
      0,
      1,
      0,
    ];
  }

  /// Light turned dark and colour taken out, over the dark paper: land
  /// dark, water and towns lighter, names light.
  static List<double> _darkMatrix(Color paper) {
    const strength = 0.7;
    final tint = <double>[paper.r, paper.g, paper.b];
    return <double>[
      for (var c = 0; c < 3; c++) ...<double>[
        for (var i = 0; i < 3; i++) -strength * _luminance[i],
        0,
        strength * 255 + tint[c] * 255 * 0.9,
      ],
      0,
      0,
      0,
      1,
      0,
    ];
  }

  /// Who made the map, as its licence asks to be said.
  static Widget attribution(BuildContext context) {
    final t = Tones.of(context);
    return SimpleAttributionLayer(
      backgroundColor: t.paper.withValues(alpha: 0.8),
      builder: (context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: () => unawaited(
            launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),
          ),
          child: Text(
            '© OpenStreetMap-bijdragers',
            style: TextStyle(fontSize: 11, color: t.muted),
          ),
        ),
      ),
    );
  }
}

class _MapTilesState extends State<MapTiles> {
  // TileLayer disposes its provider (and HTTP client). Keep one per mounted
  // layer, sharing only the disk cache across places and map views.
  late TileLayer _layer = _newLayer();
  bool _failed = false;

  TileLayer _newLayer() => TileLayer(
    key: UniqueKey(),
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'dev.voorouder.voorouder',
    tileProvider: NetworkTileProvider(
      cachingProvider: widget.cache ?? MapTiles._cache,
    ),
    tileDisplay: const TileDisplay.instantaneous(),
    // Start the visible tiles immediately. Skip the ring of offscreen tiles
    // and coalesce rapid wheel events without delaying the final view.
    panBuffer: 0,
    tileUpdateTransformer: TileUpdateTransformers.throttle(
      const Duration(milliseconds: 80),
    ),
    evictErrorTileStrategy: EvictErrorTileStrategy.notVisible,
    errorTileCallback: (_, _, _) {
      if (mounted && !_failed) setState(() => _failed = true);
    },
  );

  void _retry() {
    setState(() {
      _failed = false;
      _layer = _newLayer();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColorFiltered(
          colorFilter: ColorFilter.matrix(
            dark
                ? MapTiles._darkMatrix(t.paper)
                : MapTiles._lightMatrix(t.paper),
          ),
          child: _layer,
        ),
        if (_failed)
          Positioned(
            top: 8,
            left: 8,
            child: Material(
              color: t.paper,
              borderRadius: AppTheme.radius,
              child: TextButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh),
                label: const Text('Kaart opnieuw laden'),
              ),
            ),
          ),
      ],
    );
  }
}
