import AppIntents

/// Runs disambiguation in the main app process when invoked from Control Center (not in the widget extension).
@available(iOSApplicationExtension, unavailable)
extension LogSetMenuIntent: ForegroundContinuableIntent {}
