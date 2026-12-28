import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/discovery_model.dart';
import '../../services/place_photos.dart';

class RecommendationPhoto extends StatelessWidget {
  const RecommendationPhoto({
    super.key,
    required this.item,
    required this.placeholder,
    this.compact = false,
  });
  final Discovery item;
  final Widget placeholder;
  final bool compact;

  void credits(BuildContext context, PlacePhoto photo) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Photo credit'),
        content: Text(
          photo.webSource != null
              ? '${photo.file}\n${photo.source.host}\n\nIllustrative photo. Tap Open source to see the original.'
              : '${photo.file.substring(5)}\n${photo.author} · ${photo.license}\n\nIllustrative photo from Wikimedia Commons. The image is cropped to fit the card and may show a similar dish or location.',
        ),
        actions: [
          TextButton(
            onPressed: () => launchUrl(photo.source),
            child: Text(
              photo.webSource == null ? 'Source and license' : 'Open source',
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PlacePhoto?>(
      key: ValueKey((item.id, item.title)),
      future: PlacePhotos.shared.lookup(item),
      builder: (ctx, snapshot) {
        final photo = snapshot.data;
        if (photo == null) return placeholder;
        Widget frame(
          BuildContext context,
          Widget child,
          int? frame,
          bool sync,
        ) {
          if (frame == null) return placeholder;
          return Stack(
            fit: StackFit.expand,
            children: [
              child,
              Positioned(
                bottom: 4,
                right: 5,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => credits(context, photo),
                    child: compact
                        ? const Padding(
                            padding: EdgeInsets.all(5),
                            child: Icon(
                              Icons.info_outline,
                              size: 14,
                              color: Colors.white,
                            ),
                          )
                        : const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Example photo',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ],
          );
        }

        return photo.path.startsWith('assets/')
            ? Image.asset(
                photo.path,
                fit: BoxFit.cover,
                frameBuilder: frame,
                errorBuilder: (_, _, _) => placeholder,
              )
            : Image.network(
                photo.path,
                fit: BoxFit.cover,
                frameBuilder: frame,
                errorBuilder: (_, _, _) => placeholder,
              );
      },
    );
  }
}
