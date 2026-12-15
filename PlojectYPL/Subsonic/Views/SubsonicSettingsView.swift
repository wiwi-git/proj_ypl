//
//  SubsonicSettingsView.swift
//  PlojectYPL
//

import SwiftUI

/// 음악 서버 등록: 주소 · 아이디 · 비밀번호, 연결 테스트 후 저장
struct SubsonicSettingsView: View {
    @Environment(SubsonicAccount.self) private var account
    @Environment(\.dismiss) private var dismiss

    @State private var urlText = ""
    @State private var username = ""
    @State private var password = ""
    @State private var status: Status = .idle

    private enum Status: Equatable {
        case idle, testing, success, failure(String)
    }

    var body: some View {
        Form {
            Section {
                TextField("서버 주소", text: $urlText, prompt: Text(verbatim: "http://192.168.0.10:4533"))
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("아이디", text: $username)
                    .textContentType(.username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("비밀번호", text: $password)
                    .textContentType(.password)
            } header: {
                Text("서버")
            } footer: {
                Text("Navidrome · Gonic · Airsonic 등 Subsonic 호환 서버. Navidrome 기본 포트는 4533입니다. 비밀번호는 기기의 키체인에 저장되고, 서버로는 비밀번호 대신 일회용 토큰을 보냅니다.")
            }

            Section {
                Button {
                    Task { await test(thenSave: false) }
                } label: {
                    HStack {
                        Label("연결 테스트", systemImage: "antenna.radiowaves.left.and.right")
                        Spacer()
                        statusView
                    }
                }
                .disabled(!canSubmit)

                Button {
                    Task { await test(thenSave: true) }
                } label: {
                    Label("저장", systemImage: "checkmark")
                        .fontWeight(.semibold)
                }
                .disabled(!canSubmit)
            }

            if case let .failure(message) = status {
                Section {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }

            if account.server != nil {
                Section {
                    Button("서버 연결 해제", role: .destructive) {
                        account.signOut()
                        dismiss()
                    }
                } footer: {
                    Text("이미 받은 곡은 지워지지 않습니다.")
                }
            }
        }
        .navigationTitle("음악 서버")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if let server = account.server, urlText.isEmpty {
                urlText = server.url.absoluteString
                username = server.username
            }
        }
        .onChange(of: [urlText, username, password]) { status = .idle }
    }

    @ViewBuilder
    private var statusView: some View {
        switch status {
        case .testing: ProgressView()
        case .success: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failure: Image(systemName: "xmark.circle.fill").foregroundStyle(.orange)
        case .idle: EmptyView()
        }
    }

    private var canSubmit: Bool {
        status != .testing && !urlText.isEmpty && !username.isEmpty && !password.isEmpty
    }

    private func test(thenSave save: Bool) async {
        guard let url = Self.normalizedURL(urlText) else {
            status = .failure("서버 주소를 확인해주세요")
            return
        }
        let server = SubsonicServer(url: url, username: username.trimmingCharacters(in: .whitespaces))
        status = .testing
        do {
            try await SubsonicClient(server: server, password: password).ping()
            status = .success
            if save {
                account.save(server, password: password)
                ToastManager.shared.show("서버를 저장했습니다")
                dismiss()
            }
        } catch {
            status = .failure(DownloadError.message(for: error))
        }
    }

    /// "192.168.0.10:4533" → "http://192.168.0.10:4533", 끝의 / 제거
    static func normalizedURL(_ text: String) -> URL? {
        var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains("://") { text = "http://" + text }
        while text.hasSuffix("/") { text.removeLast() }
        guard let url = URL(string: text),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              url.host() != nil
        else { return nil }
        return url
    }
}
