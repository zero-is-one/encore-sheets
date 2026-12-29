// Built only when tool/dev.sh turns iCloud on (docs/releasing.md).
#if ENCORE_ICLOUD

import Foundation

#if os(macOS)
  import FlutterMacOS
#else
  import Flutter
#endif

/// Encore's private folder in the user's iCloud ("encore/icloud"), for
/// cloud backups. iPad and Mac build this same file; see
/// docs/releasing.md for what the app's signing needs. The folder doesn't
/// show in the Files app, only in Settings under iCloud storage.
///
/// Putting a file here only copies it into the folder on this device: the
/// system uploads it when it likes. `waitUploaded` says when it's really in
/// iCloud, and then lets the copy on this device go. `get` fetches it back.
enum ICloudFolder {
  private static let container = "iCloud.com.encoresheets.encoreSheets"
  private static let folder = "Encore Sheets Backup"

  private static var channel: FlutterMethodChannel?
  private static let work = DispatchQueue(
    label: "encore.icloud", qos: .utility, attributes: .concurrent)

  /// Listings under way, kept until they answer.
  private static var listings: [ICloudListing] = []

  static func register(messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "encore/icloud", binaryMessenger: messenger)
    c.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "signedIn":
        result(FileManager.default.ubiquityIdentityToken != nil)
      case "prepare":
        run(result) {
          try FileManager.default.createDirectory(
            at: try root(), withIntermediateDirectories: true)
          return nil
        }
      case "list":
        list(result)
      case "put":
        run(result) {
          try put(from: try text(args, "from"), to: try url(args))
          return nil
        }
      case "waitUploaded":
        run(result) {
          try waitUploaded(try url(args), seconds: seconds(args))
          return nil
        }
      case "get":
        run(result) {
          try get(try url(args), to: try text(args, "to"), seconds: seconds(args))
          return nil
        }
      case "delete":
        run(result) {
          try delete(try url(args))
          return nil
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    channel = c
  }

  // MARK: Calls

  /// Runs [body] off the main thread and answers with what it returns.
  private static func run(_ result: @escaping FlutterResult, _ body: @escaping () throws -> Any?) {
    work.async {
      let answer: Any?
      do {
        answer = try body()
      } catch {
        answer = flutterError(error)
      }
      DispatchQueue.main.async { result(answer) }
    }
  }

  /// The folder. Asking for it can take a moment the first time, so never
  /// on the main thread.
  private static func root() throws -> URL {
    guard FileManager.default.ubiquityIdentityToken != nil,
      let home = FileManager.default.url(forUbiquityContainerIdentifier: container)
    else { throw Problem.signedOut }
    return home.appendingPathComponent(folder, isDirectory: true)
  }

  private static func text(_ args: [String: Any], _ key: String) throws -> String {
    guard let s = args[key] as? String, !s.isEmpty else { throw Problem.badCall }
    return s
  }

  private static func seconds(_ args: [String: Any]) -> TimeInterval {
    (args["seconds"] as? NSNumber)?.doubleValue ?? 300
  }

  /// `path`, which must stay inside the folder.
  private static func url(_ args: [String: Any]) throws -> URL {
    let path = try text(args, "path")
    let parts = path.split(separator: "/", omittingEmptySubsequences: false)
    guard !parts.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }) else {
      throw Problem.badCall
    }
    return try root().appendingPathComponent(path, isDirectory: false)
  }

  // MARK: Files

  private static func put(from source: String, to target: URL) throws {
    let files = FileManager.default
    try files.createDirectory(
      at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
    try coordinate { coordinator, failure in
      coordinator.coordinate(writingItemAt: target, options: .forReplacing, error: failure) { at in
        Result {
          if files.fileExists(atPath: at.path) { try files.removeItem(at: at) }
          try files.copyItem(at: URL(fileURLWithPath: source), to: at)
          // A copy keeps the date of the original: one just put in must not
          // look long unused to another device.
          try files.setAttributes([.modificationDate: Date()], ofItemAtPath: at.path)
        }
      }
    }
  }

  private static func delete(_ target: URL) throws {
    do {
      try coordinate { coordinator, failure in
        coordinator.coordinate(writingItemAt: target, options: .forDeleting, error: failure) { at in
          Result { try FileManager.default.removeItem(at: at) }
        }
      }
    } catch let error as CocoaError where error.code == .fileNoSuchFile {
      // Gone already.
    }
  }

  /// Returns once [target] is in iCloud, and frees the space its copy
  /// takes on this device.
  private static func waitUploaded(_ target: URL, seconds: TimeInterval) throws {
    try poll(target, seconds: seconds, keys: [.ubiquitousItemIsUploadedKey, .ubiquitousItemUploadingErrorKey]) {
      if $0.ubiquitousItemIsUploaded == true { return true }
      if let error = $0.ubiquitousItemUploadingError { throw error }
      return false
    }
    // Only a convenience: the system also does it when space runs low.
    try? FileManager.default.evictUbiquitousItem(at: target)
  }

  private static func get(_ target: URL, to path: String, seconds: TimeInterval) throws {
    try FileManager.default.startDownloadingUbiquitousItem(at: target)
    try poll(
      target, seconds: seconds,
      keys: [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemDownloadingErrorKey]
    ) {
      if $0.ubiquitousItemDownloadingStatus == .current { return true }
      if let error = $0.ubiquitousItemDownloadingError { throw error }
      return false
    }
    let files = FileManager.default
    let to = URL(fileURLWithPath: path)
    try coordinate { coordinator, failure in
      coordinator.coordinate(readingItemAt: target, options: [], error: failure) { at in
        Result {
          if files.fileExists(atPath: to.path) { try files.removeItem(at: to) }
          try files.copyItem(at: at, to: to)
        }
      }
    }
    try? files.evictUbiquitousItem(at: target)
  }

  /// Asks about [target] twice a second until [done], for [seconds].
  private static func poll(
    _ target: URL, seconds: TimeInterval, keys: Set<URLResourceKey>,
    until done: (URLResourceValues) throws -> Bool
  ) throws {
    let limit = Date().addingTimeInterval(seconds)
    while true {
      // A URL remembers its answers: ask afresh each time.
      var fresh = target
      fresh.removeAllCachedResourceValues()
      if try done(fresh.resourceValues(forKeys: keys)) { return }
      if Date() > limit { throw Problem.timedOut }
      Thread.sleep(forTimeInterval: 0.5)
    }
  }

  /// Runs a file coordinator's call, whose block hands back a Result, and
  /// throws what went wrong with either.
  private static func coordinate(
    _ body: (Coordinator, NSErrorPointer) -> Void
  ) throws {
    let coordinator = Coordinator()
    var failure: NSError?
    body(coordinator, &failure)
    if let failure { throw failure }
    try coordinator.outcome.get()
  }

  // MARK: Listing

  private static func list(_ result: @escaping FlutterResult) {
    work.async {
      do {
        _ = try root()
      } catch {
        let answer = flutterError(error)
        DispatchQueue.main.async { result(answer) }
        return
      }
      DispatchQueue.main.async {
        var listing: ICloudListing?
        listing = ICloudListing(folder: folder) { items in
          listings.removeAll { $0 === listing }
          listing = nil
          result(items)
        }
        guard let begun = listing else { return }
        listings.append(begun)
        begun.start()
      }
    }
  }

  // MARK: Errors

  private enum Problem: Error {
    case signedOut
    case timedOut
    case badCall
  }

  /// [error] as Dart knows it: signedOut, full, offline, missing or failed.
  private static func flutterError(_ error: Error) -> FlutterError {
    let code: String
    switch error {
    case Problem.signedOut: code = "signedOut"
    case Problem.timedOut: code = "offline"
    case let e as CocoaError:
      switch e.code {
      case .ubiquitousFileNotUploadedDueToQuota: code = "full"
      case .ubiquitousFileUnavailable, .ubiquitousFileUbiquityServerNotAvailable: code = "offline"
      case .fileNoSuchFile, .fileReadNoSuchFile: code = "missing"
      default: code = "failed"
      }
    default: code = "failed"
    }
    return FlutterError(code: code, message: error.localizedDescription, details: nil)
  }
}

/// A file coordinator that keeps the outcome of the work done in its block.
private final class Coordinator {
  private let coordinator = NSFileCoordinator(filePresenter: nil)
  private(set) var outcome: Result<Void, Error> = .success(())

  func coordinate(
    writingItemAt url: URL, options: NSFileCoordinator.WritingOptions, error: NSErrorPointer,
    _ body: (URL) -> Result<Void, Error>
  ) {
    coordinator.coordinate(writingItemAt: url, options: options, error: error) { outcome = body($0) }
  }

  func coordinate(
    readingItemAt url: URL, options: NSFileCoordinator.ReadingOptions, error: NSErrorPointer,
    _ body: (URL) -> Result<Void, Error>
  ) {
    coordinator.coordinate(readingItemAt: url, options: options, error: error) { outcome = body($0) }
  }
}

/// Lists every file in the folder, those not on this device among them
/// (which only a metadata query knows). On a new device the names arrive
/// over some seconds: it answers once none have come for a while, and
/// waits longer while there are none at all. Main thread only.
final class ICloudListing: NSObject {
  private let query = NSMetadataQuery()
  private let marker: String
  private let begun = Date()
  private var done: (([[String: Any]]) -> Void)?
  private var quiet: Timer?

  private static let settled: TimeInterval = 2
  private static let empty: TimeInterval = 20
  /// Files being uploaded keep reporting: answer by now whatever happens.
  private static let longest: TimeInterval = 60

  init(folder: String, done: @escaping ([[String: Any]]) -> Void) {
    marker = "/\(folder)/"
    self.done = done
    super.init()
    query.searchScopes = [NSMetadataQueryUbiquitousDataScope]
    query.predicate = NSPredicate(format: "%K LIKE '*'", NSMetadataItemFSNameKey)
  }

  func start() {
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(changed), name: .NSMetadataQueryDidFinishGathering, object: query)
    center.addObserver(
      self, selector: #selector(changed), name: .NSMetadataQueryDidUpdate, object: query)
    query.start()
    // Even if the query never reports.
    wait(Self.empty)
  }

  @objc private func changed() {
    query.disableUpdates()
    let none = items().isEmpty
    query.enableUpdates()
    if !none { wait(Self.settled) }
  }

  private func wait(_ seconds: TimeInterval) {
    quiet?.invalidate()
    let left = max(0, Self.longest - Date().timeIntervalSince(begun))
    quiet = Timer.scheduledTimer(withTimeInterval: min(seconds, left), repeats: false) { [weak self] _ in
      self?.finish()
    }
  }

  private func finish() {
    guard let done else { return }
    self.done = nil
    query.disableUpdates()
    let found = items()
    query.stop()
    NotificationCenter.default.removeObserver(self)
    done(found)
  }

  private func items() -> [[String: Any]] {
    (0..<query.resultCount).compactMap { i in
      guard let item = query.result(at: i) as? NSMetadataItem,
        let url = item.value(forAttribute: NSMetadataItemURLKey) as? URL,
        item.value(forAttribute: NSMetadataItemContentTypeKey) as? String != "public.folder"
      else { return nil }
      // Compared by the folder's name: a file not on this device gives its
      // path with or without /private in front.
      guard let top = url.path.range(of: marker) else { return nil }
      let changed = item.value(forAttribute: NSMetadataItemFSContentChangeDateKey) as? Date
      return [
        "path": String(url.path[top.upperBound...]),
        "size": (item.value(forAttribute: NSMetadataItemFSSizeKey) as? NSNumber)?.int64Value ?? 0,
        "modified": Int64((changed?.timeIntervalSince1970 ?? 0) * 1000),
        "uploaded": (item.value(forAttribute: NSMetadataUbiquitousItemIsUploadedKey) as? NSNumber)?
          .boolValue ?? false,
      ]
    }
  }
}

#endif
