import Foundation

enum AppInfo {
  static var shortVersion: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
  }

  static var buildNumber: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
  }

  /// Identifies the app in outbound HTTP requests.
  ///
  /// URLSession's default agent is derived from the bundle name — `Llama/0.42.0
  /// CFNetwork/… Darwin/…` — which is too generic to filter on (llama.cpp and
  /// several unrelated tools share the token). Hugging Face keys its request
  /// logs on User-Agent, so an explicit, stable string is what makes model
  /// downloads attributable to this app rather than lost in generic traffic.
  ///
  /// Unreleased builds report version `0.0.0` (the Xcode default), which keeps
  /// local development out of any download metric derived from this.
  static var userAgent: String {
    let os = ProcessInfo.processInfo.operatingSystemVersion
    #if arch(x86_64)
      let architecture = "x86_64"
    #else
      let architecture = "arm64"
    #endif
    return "llama-app/\(shortVersion) (macOS \(os.majorVersion).\(os.minorVersion); \(architecture))"
  }

  /// Checks for `LB_DEBUG_UI` environment variable to enable visual layout debugging
  static var isUIDebugEnabled: Bool {
    ProcessInfo.processInfo.environment["LB_DEBUG_UI"] != nil
  }
}
