//
//  MainScreen.swift
//  PlojectYPL
//
//  Created by 위대연 on 11/28/24.
//

import SwiftUI
extension NSNotification.Name {
    static let changedContInfo = NSNotification.Name(rawValue: "changed_cont_info")
}

enum Screen {
    case download
//    case setting
}

struct MainScreen: View {
    @StateObject var player: MusicPlayer = .init()
    @State private var path = NavigationPath()
    
    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                PlayListView(path: $path)
                ControllBarView(path: $path)
            }
            .navigationDestination(for: Screen.self) { screen in
                switch screen {
                case .download:
                    DownloadView()
//                case .setting:
                }
            } // navigationDestination
        }// NavigationStack
        .toast()
        .environmentObject(player)
    }
}

#Preview {
    MainScreen()
}

