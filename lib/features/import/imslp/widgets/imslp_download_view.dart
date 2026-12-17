import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/friendly_error.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../report/problem_messages.dart';
import '../../cloud/widgets/cloud_browser_parts.dart';
import '../../cloud/widgets/cloud_dialog.dart';

/// Shows IMSLP's own download page for file [index] in a web view, where
/// the person passes IMSLP's human check and disclaimer themselves (the
/// app never answers them). When the page goes to the PDF, the view stops
/// it and fetches the file with the same session, then hands its bytes to
/// [onPdf].
class ImslpDownloadView extends StatefulWidget {
  const ImslpDownloadView({
    required this.index,
    required this.onPdf,
    super.key,
  });

  final int index;
  final ValueChanged<Uint8List> onPdf;

  @override
  State<ImslpDownloadView> createState() => _ImslpDownloadViewState();
}

class _ImslpDownloadViewState extends State<ImslpDownloadView> {
  InAppWebViewController? _web;

  /// The page the PDF link was on (sent as the referrer).
  WebUri? _page;
  bool _fetching = false;
  String? _error;

  /// What [_error] is about, when something failed.
  Object? _cause;

  /// A link straight to a PDF file (IMSLP's mirrors keep the name).
  static bool _pdfLink(Uri? url) =>
      url != null && url.path.toLowerCase().endsWith('.pdf');

  Future<void> _fetch(WebUri url) async {
    if (_fetching) return;
    final l10n = context.l10n;
    setState(() {
      _fetching = true;
      _error = null;
      _cause = null;
    });
    try {
      final web = _web;
      final cookies = await CookieManager.instance().getCookies(
        url: url,
        webViewController: web,
      );
      final agent = await web?.evaluateJavascript(
        source: 'navigator.userAgent',
      );
      final res = await http.get(
        url,
        headers: {
          if (cookies.isNotEmpty)
            'Cookie': cookies.map((c) => '${c.name}=${c.value}').join('; '),
          if (agent is String) 'User-Agent': agent,
          if (_page != null) 'Referer': _page.toString(),
        },
      );
      final bytes = res.bodyBytes;
      if (res.statusCode != 200) throw 'status ${res.statusCode}';
      if (!_isPdf(bytes)) {
        if (!mounted) return;
        return setState(() {
          _fetching = false;
          _error = l10n.imslpNotPdf;
        });
      }
      if (mounted) widget.onPdf(bytes);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _fetching = false;
        _error = l10n.imslpDownloadFailed(friendlyError(l10n, e));
        _cause = e;
      });
    }
  }

  static bool _isPdf(Uint8List b) =>
      b.length > 4 &&
      b[0] == 0x25 &&
      b[1] == 0x50 &&
      b[2] == 0x44 &&
      b[3] == 0x46;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text(
          _fetching ? l10n.imslpDownloading : l10n.imslpDownloadHint,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textTertiary,
          ).copyWith(height: 1.45),
        ),
        if (_error != null) CloudErrorText(_error!),
        if (_cause case final e? when isUnexpected(e))
          ReportLink('downloading from IMSLP', e),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                InAppWebView(
                  initialUrlRequest: URLRequest(
                    url: WebUri(
                      'https://imslp.org/wiki/Special:ImagefromIndex/'
                      '${widget.index}',
                    ),
                  ),
                  initialSettings: InAppWebViewSettings(
                    useShouldOverrideUrlLoading: true,
                    useOnDownloadStart: true,
                    useOnNavigationResponse: true,
                    transparentBackground: false,
                  ),
                  onWebViewCreated: (c) => _web = c,
                  onLoadStop: (c, url) {
                    // Where the page shows a PDF itself (Windows).
                    if (_pdfLink(url)) {
                      unawaited(_fetch(url!));
                    } else {
                      _page = url;
                    }
                  },
                  shouldOverrideUrlLoading: (c, action) async {
                    final url = action.request.url;
                    if (!_pdfLink(url)) return NavigationActionPolicy.ALLOW;
                    unawaited(_fetch(url!));
                    return NavigationActionPolicy.CANCEL;
                  },
                  onNavigationResponse: (c, nav) async {
                    final res = nav.response;
                    final url = res?.url;
                    if (res?.mimeType != 'application/pdf' || url == null) {
                      return NavigationResponseAction.ALLOW;
                    }
                    unawaited(_fetch(url));
                    return NavigationResponseAction.CANCEL;
                  },
                  onDownloadStarting: (c, request) {
                    unawaited(_fetch(request.url));
                    return DownloadStartResponse(
                      handled: true,
                      action: DownloadStartResponseAction.CANCEL,
                    );
                  },
                ),
                if (_fetching)
                  const ColoredBox(
                    color: Color(0xB3000000),
                    child: Center(child: CloudSpinner()),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
