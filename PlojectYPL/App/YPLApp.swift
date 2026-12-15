//
//  YPLApp.swift
//  PlojectYPL
//

import SwiftUI

@main
struct YPLApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            MainScreen()
        }
    }
}
