import 'dart:ui' as ui;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';

import 'page_renders.dart';

/// A widget's hold on one page drawing from [PageRenders]: it takes the
/// best drawing there is at once, watches for a sharper one when that
/// isn't enough, and gives each handle back when done with it, so the
/// cache counts the pixels on screen ([PageRenders.giveBack]).
mixin PageRenderWatch<T extends StatefulWidget> on State<T> {
  PageRenderKey? _key;
  ui.Image? _image;
  bool _failed = false;

  Widget placeholder(Color color) => ColoredBox(
    color: color,
    child: !_failed
        ? null
        : Center(
            child: IconButton(
              tooltip: context.l10n.commonRetry,
              icon: const Icon(TablerIcons.refresh),
              onPressed: () => setState(() {
                _key = null;
              }),
            ),
          ),
  );

  /// The cache entry [_image] came from (may be another size of [_key]).
  PageRenderKey? _imageKey;
  VoidCallback? _unwatch;
  ValueChanged<PageRenderDemand>? _prioritize;

  PageRenders get _renders => PageRenders.shared;

  /// The drawing to paint, if any yet (possibly smaller than asked for).
  ui.Image? get pageImage => _image;

  @override
  void dispose() {
    _unwatch?.call();
    _image?.dispose();
    if (_imageKey case final k?) _renders.giveBack(k);
    super.dispose();
  }

  /// Asks for [key]'s drawing at [demand]; called on every build, and only
  /// a new key starts a new request.
  void watchPage(PageRenderKey key, PageRenderDemand demand) {
    if (key == _key) {
      _prioritize?.call(demand);
      return;
    }
    _unwatch?.call();
    _unwatch = null;
    _prioritize = null;
    final oldKey = _key;
    _key = key;
    _failed = false;
    final samePage =
        oldKey?.document == key.document && oldKey?.page == key.page;
    final currentWidth = samePage ? (_image?.width ?? 0) : 0;
    if (currentWidth >= key.width) return;

    final cached = _renders.take(key);
    if (cached != null) {
      if (!samePage || cached.image.width > currentWidth) {
        _replaceImage(cached.image, cached.key);
      } else {
        cached.image.dispose();
        _renders.giveBack(cached.key);
      }
    } else if (!samePage) {
      _replaceImage(null, null);
    }
    if (cached?.sufficient == true) return;
    final watch = _renders.watch(
      key,
      demand,
      (image) {
        final actual = (
          document: key.document,
          page: key.page,
          width: image.width < key.width ? image.width : key.width,
        );
        if ((_image?.width ?? 0) >= image.width) {
          image.dispose();
          _renders.giveBack(actual);
          return;
        }
        setState(() => _replaceImage(image, actual));
      },
      hasPreview: _image != null,
      onFailure: () {
        if (mounted && _key == key && _image == null) {
          setState(() => _failed = true);
        }
      },
    );
    _unwatch = watch.release;
    _prioritize = watch.prioritize;
  }

  void _replaceImage(ui.Image? image, PageRenderKey? key) {
    final old = _image;
    final oldKey = _imageKey;
    _image = image;
    _imageKey = key;
    // The old handle may still be painting this frame.
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        old.dispose();
        if (oldKey != null) _renders.giveBack(oldKey);
      });
    }
  }
}
