import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../theme/app_theme.dart';

const hyderabad = LatLng(17.44, 78.42);

/// OpenStreetMap, toned down so the data on top stands out.
class CityMap extends StatelessWidget {
  const CityMap({super.key, required this.layers, this.controller, this.center = hyderabad, this.zoom = 11, this.fit, this.onTap, this.interactive = true});
  final List<Widget> layers;
  final MapController? controller;
  final LatLng center;
  final double zoom;
  final LatLngBounds? fit;
  final ValueChanged<LatLng>? onTap;
  final bool interactive;

  static const _quiet = ColorFilter.matrix([
    0.45, 0.45, 0.10, 0, 6, //
    0.25, 0.65, 0.10, 0, 8, //
    0.25, 0.45, 0.30, 0, 6, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) => FlutterMap(
        mapController: controller,
        options: MapOptions(
          initialCenter: center,
          initialZoom: zoom,
          initialCameraFit: fit == null ? null : CameraFit.bounds(bounds: fit!, padding: const EdgeInsets.all(48), maxZoom: 14),
          minZoom: 4,
          maxZoom: 18,
          backgroundColor: const Color(0xFFDDE4E2),
          interactionOptions: InteractionOptions(
            flags: interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none,
          ),
          onTap: onTap == null ? null : (_, point) => onTap!(point),
        ),
        children: [
          ColorFiltered(
            colorFilter: _quiet,
            child: TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.civicsafe.civicsafe',
            ),
          ),
          ...layers,
          Align(
            alignment: Alignment.bottomRight,
            child: Container(
              color: Colors.white70,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: Text('© OpenStreetMap contributors', style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 11)),
            ),
          ),
        ],
      );
}

Marker pinAt(LatLng point) => Marker(
      point: point,
      width: 48,
      height: 48,
      alignment: Alignment.topCenter,
      child: const Icon(Icons.location_on, size: 48, color: AppColors.danger, semanticLabel: 'Problem location'),
    );
