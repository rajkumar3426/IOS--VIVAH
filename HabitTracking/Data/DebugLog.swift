import Foundation

/// Console logging that ships as nothing.
///
/// The app narrates what it is doing — usernames it is re-logging in as, whole
/// server responses, paths of the proof files it uploads. That is exactly what
/// you want on a development device and exactly what should not be in a
/// shipping build: `print` writes to the system log, which survives the app,
/// is readable from a connected Mac, and is visible to anything else on the
/// device with log access.
///
/// The message is an `@autoclosure`, so in a Release build the interpolation is
/// never even evaluated — no string is built and nothing is written.
func debugLog(_ message: @autoclosure () -> String) {
    #if DEBUG
    print(message())
    #endif
}
