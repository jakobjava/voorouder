/// A small map of one place.
library;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../look/theme.dart';
import 'map_tiles.dart';

class PlaceMap extends StatelessWidget {
  const PlaceMap({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.tiles,
    this.height = 240,
  });

  final double latitude;
  final double longitude;
  final bool tiles;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = Tones.of(context);
    final point = LatLng(latitude, longitude);
    return Container(
      height: height,
      decoration: BoxDecoration(
        border: Border.all(color: t.line),
        borderRadius: AppTheme.radius,
      ),
      clipBehavior: Clip.antiAlias,
      child: FlutterMap(
        options: MapOptions(
          initialCenter: point,
          initialZoom: 11,
          backgroundColor: t.panel,
        ),
        children: <Widget>[
          if (tiles) MapTiles.layer(context),
          MarkerLayer(
            markers: <Marker>[
              Marker(
                point: point,
                width: 18,
                height: 18,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: t.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: t.paper, width: 3),
                  ),
                ),
              ),
            ],
          ),
          if (tiles) MapTiles.attribution(context),
        ],
      ),
    );
  }
}
