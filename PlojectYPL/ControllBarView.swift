//
//  ControllBarView.swift
//  PlojectYPL
//
//  Created by 위대연 on 3/24/25.
//

import SwiftUI

struct ControllButton: View {
    let text: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.title)
                .frame(width: 50)
                .foregroundColor(.white)
                .background(Color.blue)
                .cornerRadius(10)
        }
    }
}

struct MenuButton: View {
    let text: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(text)
                .padding(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
        }
        .foregroundColor(.white)
        .background(Color.blue)
        .cornerRadius(10)
        .font(Font.title3)
        .padding(.horizontal, 4)
    }
}

struct ControllBarView: View {
    @EnvironmentObject var player: MusicPlayer
    @Binding var path: NavigationPath
    
    private func minuteString(to timeInterval: TimeInterval) -> String {
        let minutes = Int(timeInterval) / 60
        let seconds = Int(timeInterval) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    var body: some View {
        VStack(
            alignment: .leading,
            spacing: 4,
            content: {
                HStack {
                    // list update
                    MenuButton(text: "Reload") {
                        player.loadList()
                    }
                    // download view
                    MenuButton(text: "Download") {
                        print("downloadview")
                        path.append(Screen.download)
                    }
                }.padding(.horizontal, 8)
                
                // current music info
                HStack {
                    Image(systemName: "star")
                    Text(player.currentMusic?.title ?? "no title")
                }.padding(.horizontal, 8)
                
                // current music player bar
                HStack(content: {
                    Text("\(minuteString(to: player.currentTime))")
                    Slider(value: $player.currentTime, in: 0...player.duration) { isEditing in
                        if !isEditing {
                            player.seek(to: player.currentTime)
                        }
                    }
                    Text("\(minuteString(to: player.duration))")
                })
                .padding(.horizontal, 8)
                
                HStack(content: {
                    Spacer()
                    
                    ControllButton(text: "❮") {
                        _ = player.previousMusic()
                    }
                    ControllButton(text: player.isPlaying ? "❚❚" : "▶︎") {
                        _ = player.play()
                    }
                    //          .disabled(true)
                    ControllButton(text: "❯") {
                        _ = player.nextMusic()
                    }
                    ControllButton(text:
                                    player.playMode == .normal ?
                                   "→" : player.playMode == .one_loop ? "1" : "↺")
                    {
                    _ = player.chnagePlayeMode()
                    }
                    
                    Spacer()
                })// HStack
                
                Color.clear
                    .frame(height: 8)
            })
    }
    
}
 
