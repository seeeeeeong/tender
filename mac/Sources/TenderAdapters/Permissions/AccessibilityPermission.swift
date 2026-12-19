import ApplicationServices

public enum AccessibilityPermission {
    public static func isGranted(promptingIfMissing prompt: Bool) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
}
