# YPL 구조 문서

로컬 mp3를 재생하는 개인용 iOS 음악 플레이어. 음악은 로컬 downloader 서버에서 받아온다.
SwiftUI + Observation(`@Observable`), iOS 17 이상.

---

## 1. 전체 구성도

```mermaid
flowchart TB
    subgraph App["App"]
        YPLApp["YPLApp<br/>(@main)"] --> MainScreen
    end

    subgraph UI["화면"]
        MainScreen["MainScreen<br/>NavigationStack + 미니플레이어 + 시트"]
        LibraryView["LibraryView<br/>곡 목록"]
        MiniPlayerView["MiniPlayerView<br/>하단 재생바"]
        NowPlayingView["NowPlayingView<br/>전체 플레이어 (시트)"]
        DownloadView["DownloadView<br/>다운로드 화면"]
    end

    subgraph Player["재생"]
        MusicPlayer["MusicPlayer<br/>@Observable, 재생 상태"]
        RemoteControl["MusicPlayer+RemoteControl<br/>잠금화면 / 제어센터"]
        MusicLibrary["MusicLibrary<br/>Documents 폴더 읽기/저장"]
    end

    subgraph Download["다운로드"]
        DownloadViewModel["DownloadViewModel<br/>단계별 상태 머신"]
        DownloadAPIClient["DownloadAPIClient<br/>서버 API"]
        FileDownloader["FileDownloader<br/>진행률 있는 파일 다운로드"]
    end

    subgraph Common["공통"]
        Toast["ToastManager<br/>.toast()"]
        ArtworkView
    end

    subgraph System["시스템 / 외부"]
        AVAudioPlayer
        MPCenter["MPRemoteCommandCenter<br/>MPNowPlayingInfoCenter"]
        Docs[("Documents/*.mp3")]
        Server[["downloader 서버"]]
    end

    MainScreen --> LibraryView & MiniPlayerView & NowPlayingView
    LibraryView -- "NavigationLink(Route.download)" --> DownloadView

    LibraryView & MiniPlayerView & NowPlayingView -. "@Environment" .-> MusicPlayer
    MusicPlayer --> AVAudioPlayer
    MusicPlayer --> RemoteControl --> MPCenter
    MusicPlayer -- reloadLibrary --> MusicLibrary
    MusicLibrary --> Docs

    DownloadView --> DownloadViewModel
    DownloadViewModel --> DownloadAPIClient --> Server
    DownloadViewModel --> FileDownloader --> Server
    DownloadViewModel -- importFile --> MusicLibrary

    DownloadViewModel & MusicPlayer -.-> Toast
```

**의존 방향 규칙**
- 화면 → 모델 방향으로만 참조한다. 모델(`MusicPlayer`, `DownloadViewModel`)은 SwiftUI 뷰를 모른다.
- 플레이어와 다운로드는 서로 직접 참조하지 않는다. **둘 사이의 접점은 `MusicLibrary`(Documents 폴더) 하나뿐**이다.
  다운로드가 파일을 폴더에 넣으면, 라이브러리 화면이 다시 나타날 때(`.task`)나 당겨서 새로고침할 때 목록에 반영된다.

---

## 2. 화면 구성

```mermaid
flowchart LR
    Lib["라이브러리<br/>(LibraryView)"] -- "↓ 버튼" --> DL["음악 다운로드<br/>(DownloadView)"]
    Lib -- "곡 탭 → 재생" --> Mini["미니플레이어<br/>(곡이 선택되면 하단에 표시)"]
    Mini -- "탭" --> Now["전체 플레이어 시트<br/>(NowPlayingView)"]
    Now -- "아래로 스와이프" --> Lib
```

미니플레이어는 `MainScreen`에서 `NavigationStack` 바깥의 `safeAreaInset`으로 붙어 있어서 다운로드 화면에서도 보인다.

---

## 3. 재생 흐름 (MusicPlayer)

```mermaid
stateDiagram-v2
    [*] --> 선택안됨: 앱 시작 / reloadLibrary
    선택안됨 --> 재생중: play(at:) / togglePlayPause (첫 곡)
    재생중 --> 일시정지: pause() / 전화 등 인터럽트
    일시정지 --> 재생중: resume() / 인터럽트 끝(shouldResume)
    재생중 --> 재생중: 곡 끝 → handleTrackFinished\n(loopOne: 같은 곡, 그 외: playNext)
    재생중 --> 일시정지: 목록 끝 + normal 모드\n(처음 위치로 되돌림)
    재생중 --> 선택안됨: 재생 중인 파일이 폴더에서 사라짐 → stop()
```

| 기능 | 동작 |
|---|---|
| `playNext()` | 마지막 곡이면 `normal` 모드에선 멈춤, 반복 모드에선 첫 곡으로 |
| `playPrevious()` | 3초 넘게 재생했으면 곡 처음으로. 아니면 이전 곡 (반복 모드면 첫 곡 → 마지막 곡) |
| `cyclePlayMode()` | 반복 안 함 → 전체 반복 → 한 곡 반복 → … |
| 잠금화면 | 재생/일시정지/토글/이전/다음/**위치 이동(스크럽)** 지원, 태그의 앨범아트 표시 |

곡 정보는 mp3의 ID3 태그(제목/아티스트/앨범아트)를 우선 사용하고, 없으면 파일 이름을 쓴다.
곡의 `id`는 파일 URL이라서 목록을 다시 불러와도 재생 중인 곡이 그대로 유지된다.

---

## 4. 다운로드 흐름 (DownloadViewModel)

```mermaid
sequenceDiagram
    actor U as 사용자
    participant VM as DownloadViewModel
    participant API as DownloadAPIClient
    participant FD as FileDownloader
    participant S as downloader 서버
    participant L as MusicLibrary

    U->>VM: 검색 (search)
    VM->>API: fetchVideoInfo(url)
    API->>S: GET music-download/thumbnail?url=
    S-->>VM: VideoInfo (jobId, 제목, 썸네일)
    Note over VM: phase = .found

    U->>VM: 오디오 추출 (extractAudio)
    VM->>API: requestAudioExtraction(jobId)
    API->>S: POST music-download/audio
    loop 2초마다, 최대 20초
        VM->>API: fetchExtractionState(jobId)
        API->>S: GET music-download/state?jobId=
    end
    Note over VM: phase = .readyToDownload

    U->>VM: 다운로드 (download)
    VM->>FD: download(fileDownloadRequest)
    FD->>S: POST music-download/download
    FD-->>VM: 진행률 콜백 → phase = .downloading(progress)
    FD-->>VM: 임시 파일 URL
    VM->>L: importFile(title) → Documents/제목.mp3
    Note over VM: phase = .completed
```

**상태(`Phase`)와 화면에 보이는 것**

| phase | 결과 섹션의 액션 |
|---|---|
| `.idle` | (결과 없음) |
| `.searching` | 검색 버튼 옆 스피너 |
| `.found(video)` | **오디오 추출** 버튼 |
| `.extracting(video)` | "서버에서 오디오를 추출하는 중…" |
| `.readyToDownload(video)` | **다운로드** 버튼 |
| `.downloading(video, progress)` | 진행률 바 + % |
| `.completed(video)` | "라이브러리에 추가됨" + **다른 곡 받기** |

실패하면 바로 이전 단계로 돌아가고(추출 실패 → `.found`, 다운로드 실패 → `.readyToDownload`) 토스트로 이유를 보여준다.

---

## 5. 코드 지도

```
PlojectYPL/
├── App/
│   ├── YPLApp.swift                  @main. WindowGroup { MainScreen() }
│   └── MainScreen.swift              Route enum, NavigationStack, 미니플레이어(safeAreaInset), 플레이어 시트,
│                                     MusicPlayer를 environment로 주입, .toast()
│
├── Player/
│   ├── Track.swift                   곡 모델 (url = id, title, artist, artwork)
│   ├── PlayMode.swift                반복 모드 enum (title, symbolName, next)
│   ├── MusicLibrary.swift            Documents 폴더 담당 (파일 앱의 "YPL" 폴더)
│   │                                   migrateLegacyFolder : 예전 ypl_music 폴더의 파일을 Documents로 꺼냄
│   │                                   loadTracks()  : mp3 목록 + ID3 태그 읽기, 제목순 정렬
│   │                                   importFile()  : 받은 파일 저장 (파일명 정리, 중복 시 " (2)")
│   ├── MusicPlayer.swift             재생 상태 (@Observable @MainActor)
│   │                                   상태  : tracks, currentIndex, isPlaying, currentTime, duration, playMode
│   │                                   동작  : reloadLibrary, play(at:), togglePlayPause, pause, resume,
│   │                                           stop, seek, playNext, playPrevious, cyclePlayMode
│   │                                   내부  : 오디오 세션, 인터럽트 처리, 진행 타이머, 곡 끝 처리
│   ├── MusicPlayer+RemoteControl.swift
│   │                                 잠금화면/제어센터: configureRemoteCommands, updateNowPlayingInfo
│   └── Views/
│       ├── LibraryView.swift         곡 목록 + TrackRow, 빈 화면, 당겨서 새로고침, 다운로드 버튼
│       ├── MiniPlayerView.swift      하단 유리 캡슐 재생바 (도는 디스크 + 진행 링, 재생/다음)
│       ├── NowPlayingView.swift      전체 플레이어 (도는 LP 디스크, 톤암, 슬라이더, 유리 컨트롤 패널, 앨범아트 후광)
│       └── TonearmView.swift         LP 톤암. 재생 중엔 레코드 위, 멈추면 바깥으로 비켜남
│
├── Download/                         ← 서버 개편 시 손댈 곳
│   ├── DownloadAPIClient.swift       ★ 서버 API 전부. 엔드포인트, 요청/응답 모델, 에러
│   │                                   APIResponse<T>, VideoInfo, ExtractionState, DownloadAPIError
│   │                                   fetchVideoInfo, requestAudioExtraction, fetchExtractionState,
│   │                                   fileDownloadRequest
│   ├── FileDownloader.swift          진행률 콜백이 있는 일회용 다운로더 (HTTP 오류 응답도 걸러냄)
│   ├── DownloadViewModel.swift       단계별 상태 머신, 폴링 간격/타임아웃 상수, 서버 주소 저장(UserDefaults)
│   └── DownloadView.swift            Form 화면 (서버 / media / 결과), VideoInfoRow
│
├── Common/
│   ├── Toast.swift                   ToastManager.shared.show(...) + .toast() modifier (상단 캡슐)
│   ├── ArtworkView.swift             원형 디스크 앨범아트 (가운데 구멍, 홈) + SpinningDiscView(재생 중 회전)
│   ├── Glass.swift                   glassBackground(in:) — iOS 26 리퀴드 글래스 / 이전 버전 머티리얼
│   └── TimeInterval+Format.swift     83.4 → "1:23"
│
└── Supporting Files/                 Info.plist, Assets(AccentColor = 청록), LaunchScreen,
                                      AppIcon.icon (Icon Composer 형식 글래스 아이콘. Xcode 26의 Icon Composer로 열어 수정)
```

### 서버 개편할 때 체크리스트
1. **엔드포인트·응답 형식** → `DownloadAPIClient.swift`만 고치면 된다. 맨 위 주석에 현재 흐름이 정리돼 있다.
2. **단계가 바뀌면**(예: 추출 없이 바로 다운로드, 플레이리스트) → `DownloadViewModel.Phase`와 액션 함수, `DownloadView.actionRow`.
3. **폴링 간격/타임아웃** → `DownloadViewModel.pollingInterval`, `extractionTimeout` (현재 2초 / 20초).
4. **요청 타임아웃** → `DownloadAPIClient.requestTimeout` (15초).
5. **저장 위치·확장자** → `MusicLibrary.directory`, `fileExtension`.

---

## 6. 프로젝트 설정 메모
- 최소 iOS 17.0, Swift 5 모드.
- Xcode 프로젝트는 **폴더 동기화 그룹** 방식이다. `PlojectYPL/` 아래에 파일을 추가하거나 옮기면 Xcode에 자동으로 반영되고, `project.pbxproj`는 고칠 필요가 없다 (Xcode 16 이상 필요).
- 앱 진입점은 SwiftUI `App`이다 (AppDelegate/SceneDelegate 제거).
- Info.plist: 백그라운드 오디오, 파일 앱 공유(`UIFileSharingEnabled`), 로컬 서버용 HTTP 허용(ATS).
