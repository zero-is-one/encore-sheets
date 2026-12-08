import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// True while a page is sliding in the reader (a swipe, or a tap, key or
/// pedal turn on its way in). Frosted bars over the page stop blurring
/// while it does: a blur over a moving page has to be worked out again on
/// every frame of the slide.
ValueListenable<bool> get pageSliding => _anySliding;

final _anySliding = ValueNotifier<bool>(false);

/// The score views sliding now. Two can be up at once (one reader
/// replacing another), so one stopping doesn't end the other's slide.
final _sliding = <Object>{};

/// [view]'s page started or stopped sliding. Set during a build (a page
/// change cancelling a slide), the bars hear of it after the frame: they
/// can't build again while another part of the screen is building.
void setPageSliding(Object view, bool sliding) {
  final changed = sliding ? _sliding.add(view) : _sliding.remove(view);
  if (!changed) return;
  void publish() => _anySliding.value = _sliding.isNotEmpty;
  final scheduler = SchedulerBinding.instance;
  if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
    scheduler.addPostFrameCallback((_) => publish());
  } else {
    publish();
  }
}
