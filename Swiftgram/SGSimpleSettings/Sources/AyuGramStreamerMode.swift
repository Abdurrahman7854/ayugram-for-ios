import Foundation
import UIKit
import SGSimpleSettings
import SGLogging
import UIKitRuntimeUtils

/// Detects screen recording and captures to automatically protect sensitive content.
public final class AyuGramStreamerMode {
    public static let shared = AyuGramStreamerMode()

    private var isRecording = false
    private var observers: [NSObjectProtocol] = []
    private let lock = NSLock()

    public var isActive: Bool {
        lock.lock()
        defer { lock.unlock() }
        return isRecording && AyuGramSettings.shared.extra.streamerMode
    }

    public var isEnabled: Bool {
        return AyuGramSettings.shared.extra.streamerMode
    }

    private init() {
        setupObservers()
    }

    private func setupObservers() {
        let center = NotificationCenter.default

        // Screen recording started
        observers.append(center.addObserver(forName: UIScreen.capturedDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.updateRecordingState()
        })

        // Also check on app becoming active
        observers.append(center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.updateRecordingState()
        })

        // Initial check
        updateRecordingState()
    }

    private func updateRecordingState() {
        let mainScreen = UIScreen.main
        let recording = mainScreen.isCaptured

        lock.lock()
        let changed = self.isRecording != recording
        self.isRecording = recording
        lock.unlock()

        if changed {
            SGLogger.shared.log("AyuGramStreamerMode", "Screen recording state changed: \(recording)")
            NotificationCenter.default.post(name: AyuGramStreamerMode.didChange, object: self)

            // Apply/remove protection to sensitive views
            applyProtectionToSensitiveViews(recording: recording)
        }
    }

    private func applyProtectionToSensitiveViews(recording: Bool) {
        // When streamer mode is enabled and recording starts, protect sensitive content
        guard AyuGramSettings.shared.extra.streamerMode else { return }

        // Post notification for views to update their protection
        NotificationCenter.default.post(
            name: AyuGramStreamerMode.protectionDidChange,
            object: nil,
            userInfo: ["isProtected": recording]
        )
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}

public extension AyuGramStreamerMode {
    static let didChange = Notification.Name("AyuGram.StreamerMode.didChange")
    static let protectionDidChange = Notification.Name("AyuGram.StreamerMode.protectionDidChange")
}

/// Helper to apply streamer mode protection to a view's layer
public func ayuGramApplyStreamerModeProtection(to view: UIView) {
    let isProtected = AyuGramStreamerMode.shared.isActive
    setLayerDisableScreenshots(view.layer, isProtected)
}

/// Helper to apply streamer mode protection to a layer
public func ayuGramApplyStreamerModeProtection(to layer: CALayer) {
    let isProtected = AyuGramStreamerMode.shared.isActive
    setLayerDisableScreenshots(layer, isProtected)
}