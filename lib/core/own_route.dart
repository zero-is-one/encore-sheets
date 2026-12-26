import 'package:material_ui/material_ui.dart';

/// Closes the screen or dialog [context] is in with [result], wherever it is
/// in the stack: for what closes by itself once its work is done. Another
/// may have opened over it meanwhile (a file sent to the app), which stays.
/// Does nothing when it has closed already.
void closeOwnRoute(BuildContext context, [Object? result]) {
  if (!context.mounted) return;
  if (ModalRoute.of(context) case final route?) _close(route, result);
}

void _close(Route<Object?> route, [Object? result]) {
  final navigator = route.navigator;
  if (navigator == null || !navigator.mounted || !route.isActive) return;
  if (route.isCurrent) {
    navigator.pop(result);
  } else {
    navigator.removeRoute(route, result);
  }
}

/// The dialogs a screen (or a dialog) has open over itself, for when it
/// closes by itself: they go with it ([close]), what others opened stays.
class OwnDialogs {
  final _open = <Route<Object?>>[];

  /// What the dialog that [open] shows, at once, is answered with; also
  /// when it finds nothing to ask.
  Future<T> show<T>(BuildContext context, Future<T> Function() open) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final before = _top(navigator);
    final answer = open();
    final route = _top(navigator);
    if (route == null || route == before) return answer;
    _open.add(route);
    try {
      return await answer;
    } finally {
      _open.remove(route);
    }
  }

  void close() => [..._open.reversed].forEach(_close);

  static Route<Object?>? _top(NavigatorState navigator) {
    Route<Object?>? top;
    navigator.popUntil((r) {
      top = r;
      return true;
    });
    return top;
  }
}
