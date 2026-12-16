//
//  TrackEditView.swift
//  PlojectYPL
//

import SwiftUI

/// 곡의 제목·아티스트 고치기. 파일 태그는 그대로 두고 앱 안에 따로 저장한다.
struct TrackEditView: View {
    let track: Track

    @Environment(MusicPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var artist: String
    @State private var original: (title: String, artist: String)?

    init(track: Track) {
        self.track = track
        _title = State(initialValue: track.title)
        _artist = State(initialValue: track.artist)
    }

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedArtist: String { artist.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var hasChanges: Bool { trimmedTitle != track.title || trimmedArtist != track.artist }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        ArtworkView(image: track.artwork)
                            .frame(width: 80, height: 80)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }

                Section("제목") {
                    TextField("제목", text: $title)
                        .submitLabel(.next)
                }
                Section("아티스트") {
                    TextField("아티스트", text: $artist)
                        .submitLabel(.done)
                }

                if track.isEdited, let original {
                    Section {
                        Button("원래대로 되돌리기", systemImage: "arrow.uturn.backward") {
                            Task {
                                await player.resetTrackEdit(track)
                                dismiss()
                            }
                        }
                    } footer: {
                        Text("파일에 든 원래 정보: \(original.title)\(original.artist.isEmpty ? "" : " · \(original.artist)")")
                    }
                }

                Section {
                } footer: {
                    Text("파일 이름: \(track.url.lastPathComponent)\n바꾼 정보는 이 앱에서만 보이고, 파일 자체는 바뀌지 않습니다.")
                }
            }
            .navigationTitle("정보 수정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        Task {
                            await player.editTrack(track, title: trimmedTitle, artist: trimmedArtist)
                            dismiss()
                        }
                    }
                    .disabled(trimmedTitle.isEmpty || !hasChanges)
                }
            }
            .task { original = await MusicLibrary.originalInfo(of: track.url) }
        }
        .presentationDetents([.medium, .large])
    }
}
