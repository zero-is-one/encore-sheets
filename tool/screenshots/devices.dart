import 'package:flutter/widgets.dart';

import 'shots.dart';

/// A screen to draw the app on, and the pictures to take there.
class Device {
  const Device(
    this.name, {
    required this.pixels,
    required this.ratio,
    required this.platform,
    this.top = 0,
    this.bottom = 0,
    this.website = false,
    this.file,
  });

  /// Names the folder its pictures go to.
  final String name;

  /// The picture's exact size, as the store asks for it.
  final Size pixels;

  /// Pixels per point: a higher one makes everything in the app look bigger.
  final double ratio;

  final TargetPlatform platform;

  /// What the status bar and home bar take, in points.
  final double top, bottom;

  /// Takes the website's pictures, not the stores'.
  final bool website;

  List<Shot> get shots => website
      ? websiteShots
      : platform == TargetPlatform.android
      ? storeShots.where((s) => s.android).toList()
      : storeShots;

  /// Where the picture goes when it isn't build/screenshots/. For a device
  /// with one shot.
  final String? file;

  String pathOf(String group, Shot shot) =>
      file ?? '$screenshotsFolder/$group/$name/${shot.name}.png';
}

const screenshotsFolder = 'build/screenshots';

/// Every device, by where its pictures are used.
const devices = <String, List<Device>>{
  // The home page's pictures, kept in git. index.html has their sizes.
  'website': [
    Device(
      'tablet',
      pixels: Size(1888, 1312),
      ratio: 1.6,
      platform: TargetPlatform.android,
      website: true,
      file: 'website/images/tablet.png',
    ),
    Device(
      'phone',
      pixels: Size(774, 1678),
      ratio: 1.8,
      platform: TargetPlatform.android,
      website: true,
      file: 'website/images/phone.png',
    ),
  ],
  // https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/
  'ios': [
    Device(
      'ipad-13',
      pixels: Size(2752, 2064),
      ratio: 2,
      platform: TargetPlatform.iOS,
      bottom: 20,
    ),
    Device(
      'iphone-6.3',
      pixels: Size(1206, 2622),
      ratio: 3,
      platform: TargetPlatform.iOS,
      top: 62,
      bottom: 34,
    ),
    Device(
      'iphone-6.9',
      pixels: Size(1320, 2868),
      ratio: 3,
      platform: TargetPlatform.iOS,
      top: 62,
      bottom: 34,
    ),
    // The inner display. Its ratio and home bar are guesses: Apple gives only
    // the pixels. See the README before uploading these.
    Device(
      'iphone-duo',
      pixels: Size(2853, 2007),
      ratio: 3,
      platform: TargetPlatform.iOS,
      bottom: 20,
    ),
  ],
  // https://support.google.com/googleplay/android-developer/answer/9866151
  // 16:9 or 9:16, which Google Play asks for to feature an app.
  'android': [
    Device(
      'phone',
      pixels: Size(1080, 1920),
      ratio: 2.625,
      platform: TargetPlatform.android,
      top: 24,
      bottom: 24,
    ),
    Device(
      'tablet-7',
      pixels: Size(1920, 1080),
      ratio: 1.6,
      platform: TargetPlatform.android,
      top: 24,
      bottom: 24,
    ),
    Device(
      'tablet-10',
      pixels: Size(2560, 1440),
      ratio: 2,
      platform: TargetPlatform.android,
      top: 24,
      bottom: 24,
    ),
  ],
};
