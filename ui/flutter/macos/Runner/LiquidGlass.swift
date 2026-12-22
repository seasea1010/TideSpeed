import Cocoa
import FlutterMacOS

// Native Liquid Glass (macOS 26 Tahoe) for the floating sidebar slabs.
//
// The glass itself is the real AppKit material: an NSGlassEffectView
// platform view laid under the Flutter content of each slab, so AppKit
// does the blur, refraction, specular rim and light/dark adaptation,
// and the Flutter icons and labels paint on top of it (macOS hybrid
// composition interleaves the native view with Flutter layers in
// widget-tree order).
//
// NSGlassEffectView only exists in the macOS 26 SDK, and the build
// machine's Xcode version is not something this code can rely on, so
// the class is looked up by name at runtime and configured through
// KVC. That keeps the app building with older SDKs (deployment target
// stays 13.0) while still instantiating the genuine class on macOS 26.
// On older systems Dart never creates these views: it asks
// `isSupported` first and falls back to the in-Flutter glass.

enum LiquidGlass {
  static let viewType = "tidespeed/liquid_glass_view"
  static let channelName = "tidespeed/liquid_glass"

  static var isSupported: Bool {
    if #available(macOS 26.0, *) {
      return NSClassFromString("NSGlassEffectView") != nil
    }
    return false
  }

  /// Registers the platform-view factory and the control channel on one
  /// engine (main window and each child window get their own).
  static func register(with controller: FlutterViewController) {
    let registrar = controller.registrar(forPlugin: "TidespeedLiquidGlass")
    registrar.register(LiquidGlassViewFactory(), withId: viewType)

    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger)
    channel.setMethodCallHandler { [weak controller] call, result in
      switch call.method {
      case "isSupported":
        result(isSupported)
      case "setWindowGlass":
        // While native glass is on, the window itself goes transparent
        // so the desktop shows through the (translucent) Flutter
        // backdrop and the glass slabs refract real content behind the
        // window, not just the app's own background. Turning it off
        // restores the stock opaque window exactly.
        let enabled = (call.arguments as? Bool) ?? false
        if let controller = controller, let window = controller.view.window {
          window.isOpaque = !enabled
          window.backgroundColor = enabled ? .clear : .windowBackgroundColor
          controller.backgroundColor = enabled ? .clear : .black
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

class LiquidGlassViewFactory: NSObject, FlutterPlatformViewFactory {
  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    return LiquidGlassView(arguments: args)
  }

  func createArgsCodec() -> (FlutterMessageCodec & NSObjectProtocol)? {
    return FlutterStandardMessageCodec.sharedInstance()
  }
}

/// Host view handed to Flutter. It contains the NSGlassEffectView pinned
/// to its bounds and never takes clicks itself: hit testing returns nil
/// so pointer events fall through to the Flutter content painted above.
class LiquidGlassView: NSView {
  init(arguments args: Any?) {
    super.init(frame: .zero)

    let params = args as? [String: Any] ?? [:]
    let cornerRadius = (params["cornerRadius"] as? NSNumber)?.doubleValue ?? 20
    let tintARGB = (params["tintARGB"] as? NSNumber)?.int64Value

    guard LiquidGlass.isSupported,
      let glassClass = NSClassFromString("NSGlassEffectView") as? NSView.Type
    else {
      // Dart only creates this view when isSupported was true, so this
      // is just belt and braces: an empty transparent view.
      return
    }

    let glass = glassClass.init(frame: bounds)
    glass.autoresizingMask = [.width, .height]
    // NSGlassEffectView draws nothing without a content view to embed;
    // the Flutter content is painted above by the compositor, so the
    // embedded view is an empty placeholder that fills the slab.
    let content = NSView(frame: bounds)
    content.autoresizingMask = [.width, .height]
    glass.setValue(content, forKey: "contentView")
    glass.setValue(NSNumber(value: cornerRadius), forKey: "cornerRadius")
    if let tintARGB = tintARGB {
      let a = CGFloat((tintARGB >> 24) & 0xFF) / 255.0
      let r = CGFloat((tintARGB >> 16) & 0xFF) / 255.0
      let g = CGFloat((tintARGB >> 8) & 0xFF) / 255.0
      let b = CGFloat(tintARGB & 0xFF) / 255.0
      glass.setValue(NSColor(srgbRed: r, green: g, blue: b, alpha: a), forKey: "tintColor")
    }
    // The slab is a passive surface, not a control: keep the glass out
    // of its interactive (press/hover) behaviour where the API offers
    // the switch.
    if glass.responds(to: Selector(("setEffectIsInteractive:"))) {
      glass.setValue(NSNumber(value: false), forKey: "effectIsInteractive")
    }
    addSubview(glass)
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    // Clicks belong to the Flutter UI above the glass.
    return nil
  }
}
