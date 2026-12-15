//
//  DownloadHomeView.swift
//  PlojectYPL
//

import SwiftUI

/// 다운로드 진입 화면: 내 음악 서버(Subsonic) / 링크로 받기 + 진행 중인 다운로드 목록
struct DownloadHomeView: View {
    @Environment(SubsonicAccount.self) private var account

    var body: some View {
        Form {
            Section {
                NavigationLink(value: Route.subsonic) {
                    MenuRow(
                        title: "내 음악 서버",
                        subtitle: account.server.map { "\($0.username) · \($0.displayName)" }
                            ?? "Navidrome 등 Subsonic 호환 서버 연결",
                        systemImage: "server.rack"
                    )
                }
                NavigationLink(value: Route.linkDownload) {
                    MenuRow(
                        title: "링크로 받기",
                        subtitle: "음악 파일을 직접 가리키는 링크",
                        systemImage: "link"
                    )
                }
            } header: {
                Text("받아오기")
            }

            DownloadListSection()
        }
        .navigationTitle("음악 받기")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct MenuRow: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.medium))
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}
