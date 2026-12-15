//
//  AppDelegate.swift
//  PlojectYPL
//

import UIKit

/// SwiftUI 앱에서 UIKit 콜백이 필요한 부분만 받는다: 백그라운드 다운로드 완료로 앱이 깨어나는 경우.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // 앱이 꺼져 있는 동안 진행되던 다운로드 세션에 다시 연결한다
        _ = DownloadManager.shared
        return true
    }

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        guard identifier == DownloadManager.sessionIdentifier else {
            completionHandler()
            return
        }
        DownloadManager.shared.backgroundCompletionHandler = completionHandler
    }
}
