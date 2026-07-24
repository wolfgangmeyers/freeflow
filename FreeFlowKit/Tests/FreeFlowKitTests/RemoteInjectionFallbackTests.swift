import Foundation
import Testing

@testable import FreeFlowKit

@Suite("Remote injection fallback")
struct RemoteInjectionFallbackTests {
    private let injector = AppTextInjector()

    @Test("remote desktop clients fall back to keystrokes after unconsumed paste")
    func remoteDesktopUsesKeystrokeFallbackAfterUnconsumedPaste() {
        let context = AppContext(
            bundleID: "com.apple.ScreenSharing",
            appName: "Screen Sharing",
            windowTitle: "remote-host"
        )

        let shouldFallback = injector.shouldAttemptRemoteKeystrokeFallback(
            after: AppTextInjector.InjectionError.pasteNotConsumed,
            context: context,
            priorError: AppTextInjector.InjectionError.noFocusedElement
        )

        #expect(shouldFallback)
    }

    @Test("non-remote apps keep no-target behavior after unconsumed paste")
    func localAppsDoNotUseKeystrokeFallbackAfterUnconsumedPaste() {
        let context = AppContext(
            bundleID: "com.apple.finder",
            appName: "Finder",
            windowTitle: "Downloads"
        )

        let shouldFallback = injector.shouldAttemptRemoteKeystrokeFallback(
            after: AppTextInjector.InjectionError.pasteNotConsumed,
            context: context,
            priorError: AppTextInjector.InjectionError.noFocusedElement
        )

        #expect(!shouldFallback)
    }

    @Test("remote fallback only handles unconsumed paste failures")
    func remoteFallbackIgnoresOtherInjectionErrors() {
        let context = AppContext(
            bundleID: "com.realvnc.vncviewer",
            appName: "VNC Viewer",
            windowTitle: "remote-host"
        )

        let shouldFallback = injector.shouldAttemptRemoteKeystrokeFallback(
            after: AppTextInjector.InjectionError.noFocusedElement,
            context: context,
            priorError: AppTextInjector.InjectionError.noFocusedElement
        )

        #expect(!shouldFallback)
    }

    @Test("remote fallback requires a prior no-target accessibility failure")
    func remoteFallbackRequiresPriorNoTargetFailure() {
        let context = AppContext(
            bundleID: "com.realvnc.vncviewer",
            appName: "VNC Viewer",
            windowTitle: "remote-host"
        )

        let shouldFallback = injector.shouldAttemptRemoteKeystrokeFallback(
            after: AppTextInjector.InjectionError.pasteNotConsumed,
            context: context,
            priorError: AppTextInjector.InjectionError.accessibilityNotGranted
        )

        #expect(!shouldFallback)
    }

    @Test("remote host utilities keep no-target behavior")
    func hostUtilitiesDoNotUseKeystrokeFallbackAfterUnconsumedPaste() {
        let context = AppContext(
            bundleID: "com.splashtop.splashtop-streamer",
            appName: "Splashtop Streamer",
            windowTitle: "Settings"
        )

        let shouldFallback = injector.shouldAttemptRemoteKeystrokeFallback(
            after: AppTextInjector.InjectionError.pasteNotConsumed,
            context: context,
            priorError: AppTextInjector.InjectionError.noFocusedElement
        )

        #expect(!shouldFallback)
    }

    @Test("remote vendor helper bundle IDs keep no-target behavior")
    func vendorHelperBundleIDsDoNotUseKeystrokeFallbackAfterUnconsumedPaste() {
        let context = AppContext(
            bundleID: "com.anydesk.helper",
            appName: "AnyDesk Helper",
            windowTitle: "Settings"
        )

        let shouldFallback = injector.shouldAttemptRemoteKeystrokeFallback(
            after: AppTextInjector.InjectionError.pasteNotConsumed,
            context: context,
            priorError: AppTextInjector.InjectionError.noFocusedElement
        )

        #expect(!shouldFallback)
    }

    @Test("remote app names must match exactly")
    func remoteAppNamesMustMatchExactly() {
        let context = AppContext(
            bundleID: "com.example.windows-helper",
            appName: "Windows App Helper",
            windowTitle: "Settings"
        )

        let shouldFallback = injector.shouldAttemptRemoteKeystrokeFallback(
            after: AppTextInjector.InjectionError.pasteNotConsumed,
            context: context,
            priorError: AppTextInjector.InjectionError.noFocusedElement
        )

        #expect(!shouldFallback)
    }
}
