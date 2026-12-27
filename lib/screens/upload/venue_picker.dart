import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';

import '../../services/place_search.dart';
import '../../core/widgets/place_choices.dart';
export '../../services/place_search.dart' show parseVenueCoordinates;

class VenuePicker extends StatefulWidget {
  const VenuePicker({
    super.key,
    this.initial,
    this.address = "",
    this.confirmLabel = "Use this pin",
  });
  final String confirmLabel;
  final String address;
  final LatLng? initial;

  @override
  State<VenuePicker> createState() => _VenuePickerState();
}

class _VenuePickerState extends State<VenuePicker> {
  final map = MapController();
  final input = TextEditingController();
  late LatLng? pin = widget.initial;
  String? error;
  String? guidance;
  int generation = 0;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final venue = suggestedVenue(widget.address);
    if (venue != null &&
        (pin == null ||
            const Distance().as(LengthUnit.Kilometer, pin!, venue.point) > 5)) {
      pin = venue.point;
      guidance = venue.label;
    }
  }

  @override
  void dispose() {
    input.dispose();
    map.dispose();
    super.dispose();
  }

  void select(LatLng point) {
    FocusScope.of(context).unfocus();
    setState(() {
      generation++;
      busy = false;
      guidance = null;
      pin = point;
      input.clear();
      error = null;
    });
  }

  Future<void> locate() async {
    final query = input.text.trim();
    if (query.isEmpty || busy) return;
    final token = ++generation;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final hits = await searchPlaces(query);
      if (!mounted || token != generation) return;
      if (hits.isEmpty) {
        setState(() => error = 'No match. Try the venue and town.');
        return;
      }
      final hit = hits.length == 1
          ? hits.first
          : await choosePlace(context, hits);
      if (!mounted || token != generation || hit == null) return;
      select(hit.point);
      setState(() {
        guidance = hit.label;
        if (hit.area) pin = null;
      });
      map.move(hit.point, hit.area ? 16 : 18);
    } catch (_) {
      if (mounted && token == generation) {
        setState(
          () => error = 'Search unavailable. Tap the map or paste coordinates.',
        );
      }
    } finally {
      if (mounted && token == generation) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = pin;
    return Scaffold(
      appBar: AppBar(title: const Text('Pin the place you visited')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: input,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => locate(),
                onChanged: (_) => setState(() {
                  generation++;
                  busy = false;
                  error = null;
                }),
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: 'Place, address or latitude, longitude',
                  errorText: error,
                  suffixIcon: IconButton(
                    tooltip: 'Search for place or coordinates',
                    onPressed: locate,
                    icon: busy
                        ? const Icon(Icons.hourglass_top)
                        : const Icon(Icons.search),
                  ),
                ),
              ),
            ),
            Expanded(
              child: FlutterMap(
                mapController: map,
                options: MapOptions(
                  initialCenter: selected ?? const LatLng(4, 109),
                  initialZoom: selected == null && guidance == null ? 5 : 17,
                  maxZoom: 19,
                  onTap: (_, point) => select(point),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.nexora',
                  ),
                  if (selected != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: selected,
                          width: 42,
                          height: 42,
                          alignment: Alignment.topCenter,
                          child: const Icon(
                            Icons.location_pin,
                            color: AppColors.coral,
                            size: 42,
                          ),
                        ),
                      ],
                    ),
                  RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution(
                        '© OpenStreetMap contributors',
                        onTap: () => launchUrl(
                          Uri.https('www.openstreetmap.org', '/copyright'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  if (guidance != null || widget.address.isNotEmpty)
                    Text(
                      guidance ?? widget.address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  Text(
                    selected == null
                        ? 'Zoom in and tap the venue to drop a pin.'
                        : 'Tap to move the pin  •  ${selected.latitude.toStringAsFixed(5)}, ${selected.longitude.toStringAsFixed(5)}',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.check),
                      label: Text(widget.confirmLabel),
                      onPressed:
                          selected == null || input.text.trim().isNotEmpty
                          ? null
                          : () => Navigator.pop(context, selected),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
