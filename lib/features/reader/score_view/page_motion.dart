import 'package:flutter/foundation.dart';

/// True while a page is sliding in the reader (a swipe, or a tap, key or
/// pedal turn on its way in). Frosted bars over the page stop blurring
/// while it does: a blur over a moving page has to be worked out again on
/// every frame of the slide.
final pageSliding = ValueNotifier<bool>(false);
