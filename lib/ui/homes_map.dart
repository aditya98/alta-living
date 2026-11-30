import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/models.dart';
import '../domain/neighbourhood.dart';
import 'widgets.dart';

Future<void> openSource(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') {
    toast(context, 'This source link is not valid.');
    return;
  }
  try {
    // Invoke from a user gesture; a new browser tab is used on web.
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        toast(context, 'Could not open this source.');
      }
    }
  } catch (_) {
    if (context.mounted) {
      toast(context, 'Could not open this source.');
    }
  }
}

Map<String, List<Home>> groupHomeMarkers(List<Home> homes) {
  final groups = <String, List<Home>>{};
  for (final home in homes) {
    final point = homePoint(home);
    if (point == null) {
      continue;
    }
    final key = '${point.latitude},${point.longitude}';
    (groups[key] ??= []).add(home);
  }
  return groups;
}

class HomesMap extends StatefulWidget {
  const HomesMap({
    super.key,
    required this.homes,
    this.height = 480,
    this.showPlaces = false,
  });
  final List<Home> homes;
  final double height;
  final bool showPlaces;
  @override
  State<HomesMap> createState() => _HomesMapState();
}

class _HomesMapState extends State<HomesMap> {
  final controller = MapController();
  bool ready = false, tileError = false;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void reveal(List<Home> homes) {
    showModalBottomSheet<void>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 560),
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .75,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    homes.length == 1
                        ? homes.first.name
                        : '${homes.length} homes in ${homes.first.area}',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    homes.every(hasExactPoint)
                        ? 'Exact coordinates supplied by Alta.'
                        : 'Area-centre pin only—not the property address. Homes in the same area share this pin.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AltaColors.muted,
                      height: 1.7,
                    ),
                  ),
                  const SizedBox(height: 20),
                  for (final home in homes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 76,
                            height: 76,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: HomePhoto(home: home),
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  home.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 19,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '${money(home.monthlyRent)} / month · ${home.unitType}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                Text(
                                  home.availableUnits > 0
                                      ? 'Available for selected dates'
                                      : 'Unavailable for selected dates',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AltaColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'View ${home.name}',
                            onPressed: () {
                              Navigator.pop(context);
                              this.context.go('/homes/${home.id}');
                            },
                            icon: const Icon(Icons.arrow_forward),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = groupHomeMarkers(widget.homes);
    final missing = widget.homes.where((h) => homePoint(h) == null).length;
    final points = [
      for (final group in groups.values) homePoint(group.first)!,
      if (widget.showPlaces) ...cityPlaces.map((p) => p.point),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: widget.height,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                FlutterMap(
                  mapController: controller,
                  options: MapOptions(
                    initialCenter: const LatLng(12.938, 77.612),
                    initialZoom: 11.5,
                    initialCameraFit: points.length > 1
                        ? CameraFit.bounds(
                            bounds: LatLngBounds.fromPoints(points),
                            padding: const EdgeInsets.all(65),
                            maxZoom: 13,
                          )
                        : null,
                    interactionOptions: const InteractionOptions(
                      flags:
                          InteractiveFlag.all &
                          ~InteractiveFlag.scrollWheelZoom,
                    ),
                    minZoom: 10,
                    maxZoom: 18,
                    onMapReady: () => ready = true,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: const String.fromEnvironment(
                        'MAP_TILE_URL',
                        defaultValue:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      ),
                      userAgentPackageName: 'in.altaliving.alta_living',
                      keepBuffer: 0,
                      errorTileCallback: (_, _, _) {
                        if (mounted && !tileError) {
                          setState(() => tileError = true);
                        }
                      },
                    ),
                    if (widget.showPlaces)
                      MarkerLayer(
                        markers: cityPlaces
                            .map(
                              (place) => Marker(
                                point: place.point,
                                width: 40,
                                height: 40,
                                child: IconButton.filledTonal(
                                  tooltip: place.name,
                                  onPressed: () =>
                                      openSource(context, place.source),
                                  style: IconButton.styleFrom(
                                    backgroundColor: AltaColors.yellow,
                                  ),
                                  icon: const Icon(
                                    Icons.local_activity_outlined,
                                    size: 20,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    MarkerLayer(
                      markers: groups.values
                          .map(
                            (homes) => Marker(
                              point: homePoint(homes.first)!,
                              width: 46,
                              height: 46,
                              child: IconButton.filled(
                                tooltip: homes.length == 1
                                    ? homes.first.name
                                    : '${homes.first.area} · ${homes.length} homes',
                                style: IconButton.styleFrom(
                                  backgroundColor: homes.every(hasExactPoint)
                                      ? AltaColors.forest
                                      : const Color(0xFF6F6955),
                                  padding: const EdgeInsets.all(8),
                                ),
                                onPressed: () => reveal(homes),
                                icon: homes.length == 1
                                    ? const Icon(Icons.home_outlined, size: 22)
                                    : Text(
                                        '${homes.length}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 19,
                                        ),
                                      ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
                Positioned(
                  top: 14,
                  left: 14,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Homes in Bengaluru\nTap a pin to explore',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.6,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 12,
                  child: Column(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Zoom in',
                        onPressed: () {
                          if (ready) {
                            controller.move(
                              controller.camera.center,
                              (controller.camera.zoom + 1).clamp(10, 18),
                            );
                          }
                        },
                        icon: const Icon(Icons.add),
                      ),
                      const SizedBox(height: 6),
                      IconButton.filledTonal(
                        tooltip: 'Zoom out',
                        onPressed: () {
                          if (ready) {
                            controller.move(
                              controller.camera.center,
                              (controller.camera.zoom - 1).clamp(10, 18),
                            );
                          }
                        },
                        icon: const Icon(Icons.remove),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    color: Colors.white.withValues(alpha: .95),
                    child: TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        minimumSize: const Size(0, 32),
                      ),
                      onPressed: () => openSource(
                        context,
                        'https://www.openstreetmap.org/copyright',
                      ),
                      child: const Text(
                        '© OpenStreetMap contributors',
                        style: TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Muted pins = approximate neighbourhood centres. Green pins = exact supplied coordinates. Yellow pins = things to do. No device location is requested.',
          style: TextStyle(fontSize: 11, color: AltaColors.muted, height: 1.7),
        ),
        if (missing > 0)
          Text(
            '$missing home(s) need an area centre or exact coordinates before they can appear on the map.',
            style: const TextStyle(fontSize: 11),
          ),
        if (tileError)
          const Text(
            'Map tiles could not load. Pins are approximate; use the homes list if your network blocks the map service.',
            style: TextStyle(fontSize: 11, color: AltaColors.forest),
          ),
      ],
    );
  }
}
