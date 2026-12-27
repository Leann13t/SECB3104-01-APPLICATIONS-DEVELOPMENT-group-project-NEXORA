import 'package:flutter/material.dart';

import '../../services/place_search.dart';

Future<PlaceHit?> choosePlace(BuildContext context, List<PlaceHit> hits) =>
    showModalBottomSheet<PlaceHit>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final hit in hits)
              ListTile(
                leading: const Icon(Icons.place_outlined),
                title: Text(hit.label),
                onTap: () => Navigator.pop(ctx, hit),
              ),
            const Center(
              child: Text('Search by Photon · © OpenStreetMap contributors'),
            ),
          ],
        ),
      ),
    );
