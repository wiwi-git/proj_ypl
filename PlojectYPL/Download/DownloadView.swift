//
//  DownloadView.swift
//  PlojectYPL
//
//  Created by 위대연 on 7/8/26.
//

import SwiftUI

/// 서버 주소 + 외부 주소 입력 → 검색 → 오디오 추출 → 다운로드
struct DownloadView: View {
    @State private var model = DownloadViewModel()

    var body: some View {
        @Bindable var model = model

        Form {
            Section {
                TextField("서버 주소", text: $model.serverURLText, prompt: Text(verbatim: "http://192.168.0.10:3000"))
                    .urlInput()
            } header: {
                Text("서버")
            } footer: {
                Text("downloader 서버 주소. 입력한 값은 저장됩니다.")
            }

            Section("media") {
                HStack {
                    TextField("media 주소", text: $model.videoURLText, prompt: Text(verbatim: "https://example.com/watch?v=…"))
                        .urlInput()
                        .submitLabel(.search)
                        .onSubmit { Task { await model.search() } }

                    PasteButton(payloadType: String.self) { strings in
                        let text = strings.first ?? ""
                        Task { @MainActor in model.videoURLText = text }
                    }
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.capsule)
                }

                Button {
                    Task { await model.search() }
                } label: {
                    HStack {
                        Label("검색", systemImage: "magnifyingglass")
                        Spacer()
                        if model.phase == .searching {
                            ProgressView()
                        }
                    }
                }
                .disabled(!model.canSearch)
            }

            if let video = model.video {
                Section("결과") {
                    VideoInfoRow(video: video)
                    actionRow
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("음악 다운로드")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.default, value: model.phase)
    }

    /// 단계별로 바뀌는 버튼/진행 표시
    @ViewBuilder
    private var actionRow: some View {
        switch model.phase {
        case .found:
            Button {
                Task { await model.extractAudio() }
            } label: {
                Label("오디오 추출", systemImage: "waveform")
            }

        case .extracting:
            HStack(spacing: 10) {
                ProgressView()
                Text("서버에서 오디오를 추출하는 중…")
                    .foregroundStyle(.secondary)
            }

        case .readyToDownload:
            Button {
                Task { await model.download() }
            } label: {
                Label("다운로드", systemImage: "arrow.down.circle.fill")
                    .fontWeight(.semibold)
            }

        case let .downloading(_, progress):
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: progress)
                Text("다운로드 중… \(Int(progress * 100))%")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)

        case .completed:
            Label("라이브러리에 추가됨", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Button("다른 곡 받기", systemImage: "plus") {
                model.reset()
            }

        case .idle, .searching:
            EmptyView()
        }
    }
}

private struct VideoInfoRow: View {
    let video: VideoInfo

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: video.thumbnailURL) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    Color(.tertiarySystemFill)
                        .overlay { Image(systemName: "photo").foregroundStyle(.secondary) }
                }
            }
            .frame(width: 112, height: 63)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(video.title ?? "제목 없음")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                if let author = video.author {
                    Text(author)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private extension View {
    func urlInput() -> some View {
        self
            .keyboardType(.URL)
            .textContentType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }
}

#Preview {
    NavigationStack {
        DownloadView()
    }
    .toast()
}
