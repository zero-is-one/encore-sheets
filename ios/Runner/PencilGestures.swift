import Flutter
import UIKit

/// The Apple Pencil's double-tap and squeeze ("encore/pencil", see
/// pencil_gestures.dart), which Flutter doesn't report. Each is sent to the
/// app with what the iPad's own settings say it should do; the app decides
/// which to follow. Only the main window marks up, so only its view listens.
final class PencilGestures: NSObject, UIPencilInteractionDelegate {
  static let shared = PencilGestures()

  private var channel: FlutterMethodChannel?
  private weak var view: UIView?

  func register(messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "encore/pencil", binaryMessenger: messenger)
    c.setMethodCallHandler { call, result in
      switch call.method {
      case "state":
        // The gestures this iPad senses, each with its setting.
        var state: [String: String] = [:]
        if Self.sensesDoubleTap { state["doubleTap"] = Self.tapSetting }
        if Self.sensesSqueeze { state["squeeze"] = Self.squeezeSetting }
        result(state)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    channel = c
  }

  /// Listens on [view], once.
  func attach(to view: UIView?) {
    guard let view, view !== self.view else { return }
    let interaction = UIPencilInteraction()
    interaction.delegate = self
    view.addInteraction(interaction)
    self.view = view
  }

  private func send(_ gesture: String, _ setting: String) {
    channel?.invokeMethod("gesture", arguments: ["gesture": gesture, "preferred": setting])
  }

  // MARK: UIPencilInteractionDelegate

  /// Before iOS 17.5; later versions call the two below.
  func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
    if #available(iOS 17.5, *) { return }
    send("doubleTap", Self.tapSetting)
  }

  @available(iOS 17.5, *)
  func pencilInteraction(
    _ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap
  ) {
    send("doubleTap", Self.tapSetting)
  }

  /// A squeeze counts once it's let go.
  @available(iOS 17.5, *)
  func pencilInteraction(
    _ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze
  ) {
    if squeeze.phase == .ended { send("squeeze", Self.squeezeSetting) }
  }

  // MARK: The iPad's settings

  private static var tapSetting: String { name(UIPencilInteraction.preferredTapAction) }

  private static var squeezeSetting: String {
    if #available(iOS 17.5, *) { return name(UIPencilInteraction.preferredSqueezeAction) }
    return "unknown"
  }

  /// A setting as pencil_gestures.dart reads it.
  private static func name(_ action: UIPencilPreferredAction) -> String {
    if #available(iOS 17.5, *) {
      if action == .showContextualPalette { return "palette" }
      if action == .runSystemShortcut { return "shortcut" }
    }
    if #available(iOS 16.0, *), action == .showInkAttributes { return "palette" }
    switch action {
    case .ignore: return "ignore"
    case .switchEraser: return "eraser"
    case .switchPrevious: return "previous"
    case .showColorPalette: return "palette"
    default: return "unknown"
    }
  }

  // MARK: What the iPad senses

  /// The system doesn't say which pencils an iPad works with, so the models
  /// that work with none that has the gesture are listed, by identifier. A
  /// model newer than this list is taken to sense both.
  private static var sensesDoubleTap: Bool {
    guard let (major, minor) = model else { return false }
    // From the 2018 iPad Pro on, apart from iPad mini 5 and iPad Air 3
    // (11,1–11,4) and the plain iPads (8th to 10th generation, A16).
    if major < 8 || major == 11 || major == 12 { return false }
    return !isPlainIPad(major, minor)
  }

  private static var sensesSqueeze: Bool {
    guard #available(iOS 17.5, *), let (major, minor) = model else { return false }
    // Apple Pencil Pro: from the M2 iPad Air (14,8), M4 iPad Pro and A17 Pro
    // iPad mini on.
    if major < 14 || (major == 14 && minor < 8) { return false }
    return !isPlainIPad(major, minor)
  }

  private static func isPlainIPad(_ major: Int, _ minor: Int) -> Bool {
    (major == 13 && minor >= 18) || (major == 15 && minor >= 7)
  }

  /// This iPad's model, as in "iPad14,8"; nil on an iPhone or a Mac.
  private static let model: (Int, Int)? = {
    var id = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? ""
    if id.isEmpty {
      var info = utsname()
      uname(&info)
      id = withUnsafeBytes(of: &info.machine) { bytes in
        String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
      }
    }
    guard id.hasPrefix("iPad") else { return nil }
    let parts = id.dropFirst(4).split(separator: ",").compactMap { Int($0) }
    return parts.count == 2 ? (parts[0], parts[1]) : nil
  }()
}
