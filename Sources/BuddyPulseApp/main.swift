import AppKit

let app = NSApplication.shared

// Ensure the app appears in Dock and has a menubar (SPM executables default to .prohibited)
app.setActivationPolicy(.regular)

let delegate = AppDelegate()
app.delegate = delegate
app.run()
