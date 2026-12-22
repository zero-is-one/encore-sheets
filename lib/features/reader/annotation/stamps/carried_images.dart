import '../../../sync/model/canonical.dart';
import 'custom_stamps.dart';
import 'stamp_images.dart';

/// Picture stamps in ink that goes to another device: placed ones name
/// their picture by this device's own number for it (`img:3`), so what's
/// sent names it by its content (`img:@<hash>`, the same everywhere) and
/// carries the picture.
const carriedImagePrefix = '$imagePrefix@';

/// The id [image] ([StampImage.toJson]) goes by in ink that's sent.
String carriedImageId(Map<String, Object?> image) =>
    '$carriedImagePrefix${contentKey({'png': image['png'], 'aspect': (image['aspect'] as num? ?? 1).toDouble(), 'tint': image['tint'] != false}).substring(0, 16)}';

/// [json] with every stamp item's text ('t' of a `k: stamp` item) passed
/// through [map].
Object? mapStampIds(Object? json, String Function(String) map) =>
    switch (json) {
      final Map<Object?, Object?> m => {
        for (final e in m.entries)
          '${e.key}': e.key == 't' && m['k'] == 'stamp' && e.value is String
              ? map(e.value! as String)
              : mapStampIds(e.value, map),
      },
      final List<Object?> l => [for (final x in l) mapStampIds(x, map)],
      _ => json,
    };

/// Saved ink [ink] to send: with its pictures, under `images`, which
/// readers that don't know them skip.
Map<String, Object?> packStampImages(Map<String, Object?> ink) {
  final images = <String, Object?>{};
  final out = mapStampIds(ink, (t) {
    final image = StampImages.shared.forId(t);
    if (image == null) return t;
    images[image.carriedId] = image.toJson();
    return image.carriedId;
  });
  return {
    ...(out! as Map).cast<String, Object?>(),
    if (images.isNotEmpty) 'images': images,
  };
}

/// Ink received as [packStampImages] made it, with its pictures added here
/// (those not here yet) and named as this device does. Ink sent without
/// pictures comes back as it was.
Map<String, Object?> unpackStampImages(Map<String, Object?> ink) {
  final images = ((ink['images'] as Map?) ?? const {}).cast<String, Object?>();
  final local = CustomStamps.shared.adoptImages(images);
  final out = mapStampIds(
    {...ink}..remove('images'),
    (t) => t.startsWith(carriedImagePrefix)
        ? local[t] ?? StampImages.shared.idOf(t) ?? t
        : t,
  );
  return (out! as Map).cast();
}
