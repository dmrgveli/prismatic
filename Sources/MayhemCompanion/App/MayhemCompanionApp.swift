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
        window.backgroundColor = NSColor(red: 0.047, green: 0.047, blue: 0.055, alpha: 1.0)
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

/// Applies seamless hidden-titlebar styling as soon as the SwiftUI window attaches.
struct WindowConfigurator: NSViewRepresentable {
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
public struct MayhemCompanionApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appState = AppState()

    public init() {}

    public var body: some Scene {
        WindowGroup("Prismatic", id: "main") {
            MainShellView()
                .environment(appState)
                .background(WindowConfigurator())
                .frame(minWidth: 740, idealWidth: 1080, minHeight: 520, idealHeight: 720)
                .task {
                    appState.start()
                }
        }
        .windowStyle(.hiddenTitleBar)

        MenuBarExtra {
            MenuBarStatusView()
                .environment(appState)
        } label: {
            Image(systemName: appState.isConnected ? "sparkles.rectangle.stack.fill" : "sparkles.rectangle.stack")
                .renderingMode(.template)
        }
        .menuBarExtraStyle(.window)
    }
}
