import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

/// Builds the app's own native code: the Ogg Vorbis reader (see
/// native/stb_vorbis/README.md).
void main(List<String> args) => build(args, (input, output) async {
  if (!input.config.buildCodeAssets) return;
  final os = input.config.code.targetOS;
  await CBuilder.library(
    name: 'encore_ogg',
    assetName: 'core/audio/ogg_vorbis.dart',
    sources: ['native/stb_vorbis/ogg_vorbis.c'],
    includes: ['native/stb_vorbis'],
    // Maths is a library of its own there.
    libraries: [if (os == OS.android || os == OS.linux) 'm'],
  ).run(input: input, output: output);
});
