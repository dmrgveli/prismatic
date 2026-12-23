import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        if let iconURL = Bundle.main.url(forResource: "PrismaticIcon", withExtension: "icns"),
           let iconImage = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = iconImage
        }
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            for window in NSApp.windows {
                Self.styleEditorialWindow(window)
            }
        }
    }

    @MainActor
    static func styleEditorialWindow(_ window: NSWindow) {
        let className = NSStringFromClass(type(of: window))
        guard window.canBecomeMain,
              !(window is NSPanel),
              !className.contains("StatusBar"),
              !className.contains("MenuBar") else {
            return
        }
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = true
        window.backgroundColor = NSColor(hex: ThemeState.shared.palette.groundHex)
    }

    @MainActor
    static func focusMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        for window in NSApp.windows where window.canBecomeMain {
            window.makeKeyAndOrderFront(nil)
            break
        }
    }
}

/// Applies seamless hidden-titlebar styling as soon as the SwiftUI window attaches, and again when the skin or the map changes its colour.
struct WindowConfigurator: NSViewRepresentable {
    var ground = ThemeState.shared.palette.groundHex

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                AppDelegate.styleEditorialWindow(window)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                AppDelegate.styleEditorialWindow(window)
            }
        }
    }
}

@main
enum Launch {
    static func main() {
        InterfaceLocale.apply()
        SkinMasks.prepare()
        if let realm = AppSkin.stored.realm { RealmAssets.warm(realm, .aram) }
        MayhemCompanionApp.main()
    }
}

/// The interface is English on every Mac. Its numbers and dates follow, so that "1.336 games" never stands next to "68.5%".
enum InterfaceLocale {
    static let current = Locale(identifier: "en_GB")
    /// Has to run before anything formats its first number.
    static func apply() { UserDefaults.standard.set(current.identifier, forKey: "AppleLocale") }
}

public struct MayhemCompanionApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = AppState()

    public init() {}

    public var body: some Scene {
        WindowGroup("Prismatic", id: "main") {
            MainShellView()
                .environment(appState)
                .environment(\.locale, InterfaceLocale.current)
                .background(WindowConfigurator())
                .frame(minWidth: 740, idealWidth: 1080, minHeight: 520, idealHeight: 720)
                .task {
                    appState.start()
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    appState.archiveStore.flushPendingSaveSync()
                }
        }
        .windowStyle(.hiddenTitleBar)

        MenuBarExtra {
            MenuBarStatusView()
                .environment(appState)
                .environment(\.locale, InterfaceLocale.current)
        } label: {
            Image(systemName: appState.isConnected ? "sparkles.rectangle.stack.fill" : "sparkles.rectangle.stack")
                .renderingMode(.template)
        }
        .menuBarExtraStyle(.window)
    }
}
