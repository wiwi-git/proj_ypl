//
//  LinkDownloadView.swift
//  PlojectYPL
//
//  Created by 위대연 on 7/8/26.
//

import SwiftUI

/// 직접 파일 링크 입력 → 파일 확인 → 받기. 받는 중인 것과 끝난 것은 아래 목록에 쌓인다.
/// 다운로드는 백그라운드 세션이라 이 화면을 나가거나 앱을 내려도 계속된다.
struct LinkDownloadView: View {
    @Environment(DownloadManager.self) private var downloads

    @State private var linkText = ""
    @State private var candidate: DownloadCandidate?
    @State private var isChecking = false
    @State private var errorMessage: String?

    private let source: any DownloadSource = DirectLinkSource()

    var body: some View {
        Form {
            linkSection

            if let candidate {
                Section("파일") {
                    CandidateRow(candidate: candidate)
                    Button {
                        downloads.enqueue(candidate)
                        self.candidate = nil
                        linkText = ""
                    } label: {
                        Label("받기", systemImage: "arrow.down.circle.fill")
                            .fontWeight(.semibold)
                    }
                }
            }

            DownloadListSection()
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("링크로 받기")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.default, value: candidate)
        .animation(.default, value: downloads.items.map(\.id))
        .onChange(of: linkText) {
            candidate = nil
            errorMessage = nil
        }
    }

    // MARK: - Sections

    private var linkSection: some View {
        Section {
            HStack {
                TextField("링크", text: $linkText, prompt: Text(verbatim: "https://example.com/song.mp3"))
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { Task { await check() } }

                PasteButton(payloadType: String.self) { strings in
                    let text = strings.first ?? ""
                    Task { @MainActor in
                        linkText = text
                        await check()
                    }
                }
                .labelStyle(.iconOnly)
                .buttonBorderShape(.capsule)
            }

            Button {
                Task { await check() }
            } label: {
                HStack {
                    Label("확인", systemImage: "magnifyingglass")
                    Spacer()
                    if isChecking { ProgressView() }
                }
            }
            .disabled(isChecking || linkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("링크")
        } footer: {
            Text("mp3 · m4a · aac · wav · aiff 파일을 직접 가리키는 링크를 넣어주세요. 앱을 내려도 다운로드는 계속됩니다.")
        }
    }

    // MARK: - Actions

    private func check() async {
        let text = linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isChecking else { return }
        guard let url = URL(string: text) else {
            errorMessage = DownloadError.invalidURL.errorDescription
            return
        }

        isChecking = true
        defer { isChecking = false }
        do {
            candidate = try await source.resolve(url)
            errorMessage = nil
        } catch {
            candidate = nil
            errorMessage = DownloadError.message(for: error)
        }
    }
}

// MARK: - Rows

private struct CandidateRow: View {
    let candidate: DownloadCandidate

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color.accentColor.gradient, in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(candidate.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text(details)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var details: String {
        let format = candidate.fileExtension?.uppercased() ?? candidate.contentType ?? "형식 모름"
        let size = candidate.expectedBytes.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? "크기 모름"
        return "\(format) · \(size)"
    }
}

#Preview {
    NavigationStack {
        LinkDownloadView()
    }
    .environment(DownloadManager.shared)
    .environment(MusicPlayer())
    .toast()
}
