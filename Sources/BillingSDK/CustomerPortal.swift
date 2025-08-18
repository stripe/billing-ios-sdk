import Foundation

#if canImport(UIKit) && canImport(SafariServices)
  import UIKit
  import SafariServices
#endif

#if canImport(AppKit)
  import AppKit
#endif

public struct CustomerPortal {
  public let url: String
  public var onDismiss: (() -> Void)?

  public init(url: String, onDismiss: (() -> Void)? = nil) {
    self.url = url
    self.onDismiss = onDismiss
  }

  #if canImport(UIKit) && canImport(SafariServices)
    public func presentCustomerPortal(from presentingViewController: UIViewController) {
      guard let url = URL(string: url) else {
        return
      }

      let safariVC = SFSafariViewController(url: url)
      let delegate = SafariViewControllerDelegate(onDismiss: onDismiss)
      safariVC.delegate = delegate

      SafariDelegateManager.shared.store(delegate: delegate, for: safariVC)

      presentingViewController.present(safariVC, animated: true)
    }
  #endif

  public func redirectToCustomerPortal() {
    guard let url = URL(string: url) else {
      return
    }

    #if canImport(UIKit) && !os(macOS)
      UIApplication.shared.open(url)
    #elseif canImport(AppKit)
      NSWorkspace.shared.open(url)
    #endif
  }
}

#if canImport(UIKit) && canImport(SafariServices)
  private class SafariDelegateManager {
    static let shared = SafariDelegateManager()

    private var delegates: [ObjectIdentifier: SafariViewControllerDelegate] = [:]
    private let queue = DispatchQueue(
      label: "com.billing.safari.delegate.manager", attributes: .concurrent)

    private init() {}

    func store(delegate: SafariViewControllerDelegate, for viewController: SFSafariViewController) {
      let key = ObjectIdentifier(viewController)
      queue.async(flags: .barrier) {
        self.delegates[key] = delegate
      }
    }

    func remove(for viewController: SFSafariViewController) {
      let key = ObjectIdentifier(viewController)
      queue.async(flags: .barrier) {
        self.delegates.removeValue(forKey: key)
      }
    }
  }

  private class SafariViewControllerDelegate: NSObject, SFSafariViewControllerDelegate {
    private let onDismiss: (() -> Void)?

    init(onDismiss: (() -> Void)?) {
      self.onDismiss = onDismiss
    }

    func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
      onDismiss?()
      SafariDelegateManager.shared.remove(for: controller)
    }
  }
#endif
