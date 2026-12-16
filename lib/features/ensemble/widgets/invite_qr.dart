import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../net/ensemble_invite.dart';
import 'qr_pattern.dart';

/// The session's QR code: its code, and the addresses to connect to
/// directly. Looked up again every few seconds, as the leader may change
/// networks (a hotspot turned on) with the code on screen.
class InviteQr extends StatefulWidget {
  const InviteQr({required this.code, required this.invite, super.key});

  final String code;
  final Future<EnsembleInvite> Function() invite;

  @override
  State<InviteQr> createState() => _InviteQrState();
}

class _InviteQrState extends State<InviteQr> {
  late String _link = EnsembleInvite(widget.code).link;
  late final Timer _again;

  @override
  void initState() {
    super.initState();
    unawaited(_look());
    _again = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(_look()),
    );
  }

  @override
  void dispose() {
    _again.cancel();
    super.dispose();
  }

  Future<void> _look() async {
    final link = (await widget.invite()).link;
    if (mounted && link != _link) setState(() => _link = link);
  }

  @override
  Widget build(BuildContext context) => QrPattern(data: _link, size: 168);
}
