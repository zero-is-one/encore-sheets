import 'package:material_ui/material_ui.dart';

/// Closes the screen or dialog [context] is in with [result], wherever it is
/// in the stack: for what closes by itself once its work is done. Another
/// may have opened over it meanwhile (a file sent to the app), which stays.
/// Does nothing when it has closed already.
void closeOwnRoute(BuildContext context, [Object? result]) {
  if (!context.mounted) return;
  final route = ModalRoute.of(context);
  final navigator = route?.navigator;
  if (route == null || navigator == null || !route.isActive) return;
  if (route.isCurrent) {
    navigator.pop(result);
  } else {
    navigator.removeRoute(route, result);
  }
}
