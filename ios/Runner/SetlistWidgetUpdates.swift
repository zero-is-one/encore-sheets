import Flutter
import WidgetKit

/// Takes what the home screen widget shows from the app
/// ("encore/recent_widget", see recent_widget.dart), leaves it for the
/// widget, and has it drawn again. In a build without the widget
/// (docs/releasing.md) there is nowhere to leave it, and nothing
/// happens.
enum SetlistWidgetUpdates {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "encore/recent_widget", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "show", let json = call.arguments as? String else {
        return result(FlutterMethodNotImplemented)
      }
      do {
        if try RecentSummary.save(json) {
          WidgetCenter.shared.reloadTimelines(ofKind: RecentSummary.kind)
        }
        result(nil)
      } catch {
        result(FlutterError(code: "widget", message: error.localizedDescription, details: nil))
      }
    }
  }
}
