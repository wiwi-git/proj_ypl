//
//  PandolApp.swift
//  Pandol
//

import SwiftUI

@main
struct PandolApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            MainScreen()
        }
    }
}
