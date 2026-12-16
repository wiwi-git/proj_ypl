//
//  DownloadListSection.swift
//  PlojectYPL
//

import SwiftUI

/// 받는 중 · 끝난 다운로드 목록. 다운로드 화면들(허브, 링크로 받기)에 같이 쓴다.
/// 목록이 비어 있으면 아무것도 그리지 않는다.
struct DownloadListSection: View {
    @Environment(DownloadManager.self) private var downloads
    @Environment(MusicPlayer.self) private var player

    var body: some View {
        if !downloads.items.isEmpty {
            Section {
                ForEach(downloads.items) { item in
                    DownloadRow(item: item, onPlay: { play(item) }, onRetry: { downloads.retry(item.id) })
                        .swipeActions {
                            Button(item.isActive ? "취소" : "지우기", role: .destructive) {
                                downloads.remove(item.id)
                            }
                        }
                }
            } header: {
                HStack {
                    Text("다운로드")
                    Spacer()
                    if downloads.items.contains(where: { !$0.isActive }) {
                        Button("완료 항목 지우기") { downloads.clearFinished() }
                            .font(.caption)
                            .textCase(nil)
                    }
                }
            }
        }
    }

    private func play(_ item: DownloadItem) {
        guard case let .completed(fileURL) = item.state else { return }
        Task { await player.play(fileAt: fileURL) }
    }
}

extension MusicPlayer {
    /// 라이브러리의 특정 파일을 재생한다. 목록에 아직 없으면 한 번 다시 읽는다.
    func play(fileAt fileURL: URL) async {
        if !tracks.contains(where: { $0.url == fileURL }) {
            await reloadLibrary()
        }
        if let index = tracks.firstIndex(where: { $0.url == fileURL }) {
            play(at: index)
        } else {
            ToastManager.shared.show("라이브러리에서 파일을 찾을 수 없습니다")
        }
    }
}

private struct DownloadRow: View {
    let item: DownloadItem
    let onPlay: () -> Void
    let onRetry: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            statusIcon
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.candidate.name)
                    .font(.subheadline)
                    .lineLimit(1)
                detail
            }

            Spacer(minLength: 0)

            switch item.state {
            case .completed:
                Button("재생", systemImage: "play.fill", action: onPlay)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
            case .failed(_, canRetry: true):
                Button("다시", systemImage: "arrow.clockwise", action: onRetry)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
            default:
                EmptyView()
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch item.state {
        case .downloading:
            Image(systemName: "arrow.down.circle").foregroundStyle(Color.accentColor)
        case .importing:
            ProgressView()
        case .completed:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed:
            Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch item.state {
        case let .downloading(progress):
            VStack(alignment: .leading, spacing: 3) {
                if let progress {
                    ProgressView(value: progress)
                } else {
                    ProgressView(value: 0).opacity(0.4)
                }
                Text(progressText(progress))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        case .importing:
            Text("파일 확인 중…").font(.caption).foregroundStyle(.secondary)
        case .completed:
            Text("라이브러리에 추가됨").font(.caption).foregroundStyle(.secondary)
        case let .failed(message, _):
            Text(message).font(.caption).foregroundStyle(.orange).lineLimit(2)
        }
    }

    private func progressText(_ progress: Double?) -> String {
        let received = ByteCountFormatter.string(fromByteCount: item.receivedBytes, countStyle: .file)
        if let progress {
            return "\(Int(progress * 100))% · \(received)"
        }
        return item.receivedBytes > 0 ? received : "대기 중…"
    }
}
