import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

/// Builds the app's own native code: the Ogg Vorbis reader (see
/// native/stb_vorbis/README.md) and, where the system can read printed
/// text, the way to ask it (see native/text_reader/README.md).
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

  const name = 'encore_text';
  const asset = 'core/text_reader/system_text.dart';
  if (os == OS.windows) {
    await CBuilder.library(
      name: name,
      assetName: asset,
      sources: ['native/text_reader/text_reader_windows.cpp'],
      includes: ['native/text_reader'],
      language: Language.cpp,
      std: 'c++17',
      flags: ['/EHsc'],
      libraries: ['windowsapp'],
    ).run(input: input, output: output);
  } else if (os == OS.iOS || os == OS.macOS) {
    await CBuilder.library(
      name: name,
      assetName: asset,
      sources: ['native/text_reader/text_reader_apple.m'],
      includes: ['native/text_reader'],
      language: Language.objectiveC,
      flags: ['-fobjc-arc'],
      frameworks: ['Foundation', 'CoreGraphics', 'Vision'],
    ).run(input: input, output: output);
  }
});
