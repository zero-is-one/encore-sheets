import Flutter
import WidgetKit

/// Takes what the home screen widget shows from the app
/// ("encore/setlist_widget", see setlist_widget.dart), leaves it for the
/// widget, and has it drawn again. In a build without the widget
/// (docs/setlist-widget.md) there is nowhere to leave it, and nothing
/// happens.
enum SetlistWidgetUpdates {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "encore/setlist_widget", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "show", let json = call.arguments as? String else {
        return result(FlutterMethodNotImplemented)
      }
      do {
        if try SetlistSummary.save(json) {
          WidgetCenter.shared.reloadTimelines(ofKind: SetlistSummary.kind)
        }
        result(nil)
      } catch {
        result(FlutterError(code: "widget", message: error.localizedDescription, details: nil))
      }
    }
  }
}
