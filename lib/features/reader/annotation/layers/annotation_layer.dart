import 'dart:math';

/// A named layer of markings (Teacher, Fingering, Performance…): one
/// score's own (`ScoreInk.ownLayers`) or shared by them all
/// (`SharedLayers`).
class AnnotationLayer {
  AnnotationLayer(
    this.name, {
    this.visible = true,
    this.blended = false,
    int? id,
  }) : id = id ?? newId();

  /// Stored on each ink item, so ink stays on its layer when others are
  /// added, moved or deleted. The same on every device.
  final int id;
  String name;
  bool visible;

  /// A shared layer from before layers had a drawing order: blended layers
  /// next to each other in the list draw as one, their ink in the order it
  /// was drawn, so old markings look as they did. Reordering the layer
  /// ends it.
  bool blended;

  static final _random = Random();

  /// An id no other layer has, here or on another device: 52 random bits,
  /// always above the small numbers older layers have.
  static int newId() =>
      ((1 << 20) + _random.nextInt(1 << 20)) * (1 << 32) +
      _random.nextInt(1 << 32);

  /// The id of the layer sync keeps another device's version of some pages
  /// on: made from a fingerprint of them ([hash], hex), so every device
  /// gives it the same. Below all of [newId]'s, above the old small numbers.
  static int keptId(String hash) =>
      _keptIds + int.parse(hash.substring(0, 12), radix: 16);

  /// Whether layer [id] holds another device's version ([keptId]): such a
  /// layer starts out hidden.
  static bool isKept(int id) => id >= _keptIds && id < _keptIds * 2;

  static const _keptIds = 1 << 51;

  /// The id of a score's own layer for ink that came on a shared layer
  /// deleted here, from a fingerprint ([hash], hex) that is the same on
  /// every device. Among [newId]'s.
  static int recoveredId(String hash) =>
      (1 << 52) + int.parse(hash.substring(0, 12), radix: 16);

  /// This layer again, as a layer of its own. Another device's version
  /// ([isKept]) stays one, so its copy starts out hidden elsewhere too.
  AnnotationLayer copy({String? name}) => AnnotationLayer(
    name ?? this.name,
    visible: visible,
    id: isKept(id) ? _keptIds + (newId() & 0xFFFFFFFFFFFF) : null,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'visible': visible,
    if (blended) 'blended': true,
  };

  /// Layers as saved (a list of [toJson]); anything unreadable is left out.
  static List<AnnotationLayer> listFromJson(Object? json) => [
    for (final l in json is List ? json : const <Object?>[])
      if (l case {'id': final int id, 'name': final String name})
        AnnotationLayer(
          name,
          id: id,
          visible: l['visible'] != false,
          blended: l['blended'] == true,
        ),
  ];
}
