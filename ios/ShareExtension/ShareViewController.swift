import UIKit
import UniformTypeIdentifiers

/// Encore Sheets in the share sheet. Copies what was shared to the app's
/// inbox (ShareInbox.swift) and says so; the app imports it the next time it
/// comes forward. An extension isn't allowed to open its app.
final class ShareViewController: UIViewController {
  private let label = UILabel()
  private let spinner = UIActivityIndicatorView(style: .medium)
  private let button = UIButton(type: .system)

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    label.font = .preferredFont(forTextStyle: .headline)
    label.adjustsFontForContentSizeCategory = true
    label.textAlignment = .center
    label.numberOfLines = 0
    label.text = NSLocalizedString("Adding to Encore Sheets…", comment: "Files are being copied")
    spinner.startAnimating()
    button.setTitle(NSLocalizedString("Done", comment: "Closes the share sheet"), for: .normal)
    button.titleLabel?.font = .preferredFont(forTextStyle: .headline)
    button.isHidden = true
    button.addTarget(self, action: #selector(close), for: .touchUpInside)

    let stack = UIStackView(arrangedSubviews: [spinner, label, button])
    stack.axis = .vertical
    stack.spacing = 20
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
      stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
      button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
    ])
    save()
  }

  @objc private func close() {
    extensionContext?.completeRequest(returningItems: nil)
  }

  private func save() {
    let items = extensionContext?.inputItems as? [NSExtensionItem] ?? []
    let providers = items.flatMap { $0.attachments ?? [] }
    let batch: URL
    do {
      batch = try ShareInbox.begin()
    } catch {
      return finished(saved: 0, of: providers.count)
    }

    let group = DispatchGroup()
    let lock = NSLock()
    var saved = 0
    for (i, provider) in providers.enumerated() {
      guard let type = Self.fileType(of: provider) else { continue }
      group.enter()
      // The file is only there until this returns.
      _ = provider.loadFileRepresentation(forTypeIdentifier: type) { url, error in
        defer { group.leave() }
        guard let url else {
          NSLog("Encore: could not load a shared file: \(String(describing: error))")
          return
        }
        do {
          let dir = batch.appendingPathComponent(String(i), isDirectory: true)
          try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
          let name = Self.name(provider.suggestedName, url: url, type: type)
          try FileManager.default.copyItem(at: url, to: dir.appendingPathComponent(name))
          lock.lock()
          saved += 1
          lock.unlock()
        } catch {
          NSLog("Encore: could not save a shared file: \(error)")
        }
      }
    }
    group.notify(queue: .main) {
      do {
        if saved == 0 { throw CocoaError(.fileNoSuchFile) }
        try ShareInbox.finish(batch)
        self.finished(saved: saved, of: providers.count)
      } catch {
        try? FileManager.default.removeItem(at: batch)
        self.finished(saved: 0, of: providers.count)
      }
    }
  }

  /// The first kind of file [provider] offers (not a web address).
  private static func fileType(of provider: NSItemProvider) -> String? {
    provider.registeredTypeIdentifiers.first {
      guard let type = UTType($0) else { return false }
      return type.conforms(to: .data) && !type.conforms(to: .url)
    }
  }

  /// The importer goes by the extension, so the name always has one.
  private static func name(_ suggested: String?, url: URL, type: String) -> String {
    let fallback = url.lastPathComponent
    var name = (suggested ?? fallback).replacingOccurrences(of: "/", with: "_")
    if name.isEmpty || name.hasPrefix(".") { name = fallback }
    let ext =
      url.pathExtension.isEmpty
      ? (UTType(type)?.preferredFilenameExtension ?? "") : url.pathExtension
    if !ext.isEmpty, (name as NSString).pathExtension.lowercased() != ext.lowercased() {
      name += "." + ext
    }
    return name
  }

  private func finished(saved: Int, of total: Int) {
    spinner.stopAnimating()
    spinner.isHidden = true
    button.isHidden = false
    if saved == 0 {
      label.text = NSLocalizedString(
        "These files couldn’t be added to Encore Sheets.", comment: "Nothing could be copied")
    } else if saved < total {
      label.text = NSLocalizedString(
        "Some files couldn’t be added. Open Encore Sheets to import the rest.",
        comment: "Only some files were copied")
    } else {
      label.text = NSLocalizedString(
        "Added. Open Encore Sheets to finish importing.", comment: "The files were copied")
    }
    UIAccessibility.post(notification: .screenChanged, argument: label)
  }
}
