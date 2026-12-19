# 판돌이 구조 문서

로컬 음악 파일(mp3 · m4a · aac · wav · aiff)을 재생하는 개인용 iOS 음악 플레이어.
음악은 내 음악 서버(Navidrome 등 Subsonic API)에서 골라 받거나, 파일을 직접 가리키는 링크로 받는다 (둘 다 백그라운드 다운로드).
SwiftUI + Observation(`@Observable`), iOS 17 이상.

---

## 1. 전체 구성도

```mermaid
flowchart TB
    subgraph App["App"]
        PandolApp["PandolApp<br/>(@main)"] --> MainScreen
        AppDelegate["AppDelegate<br/>백그라운드 세션 깨우기"]
    end

    subgraph UI["화면"]
        MainScreen["MainScreen<br/>NavigationStack + 미니플레이어 + 시트"]
        LibraryView["LibraryView<br/>곡 목록"]
        MiniPlayerView["MiniPlayerView<br/>하단 재생바"]
        NowPlayingView["NowPlayingView<br/>전체 플레이어 (시트)"]
        DownloadHome["DownloadHomeView<br/>음악 받기 (진입)"]
        LinkView["LinkDownloadView<br/>링크로 받기"]
        SubsonicViews["SubsonicBrowserView 외<br/>내 음악 서버 탐색 · 설정"]
    end

    subgraph Player["재생"]
        MusicPlayer["MusicPlayer<br/>@Observable, 재생 상태"]
        RemoteControl["MusicPlayer+RemoteControl<br/>잠금화면 / 제어센터"]
        MusicLibrary["MusicLibrary<br/>Documents 폴더 읽기/저장"]
    end

    subgraph Download["다운로드"]
        DownloadSource["DownloadSource<br/>DirectLinkSource (HEAD로 미리 확인)"]
        SubsonicClient["SubsonicClient<br/>토큰 인증, 탐색 · 검색 · download 주소"]
        SubsonicAccount["SubsonicAccount<br/>서버 주소 + 키체인 비밀번호"]
        DownloadManager["DownloadManager<br/>백그라운드 URLSession, 목록, 저장"]
        AudioFormat["AudioFormat<br/>이름·MIME·파일 앞부분으로 형식 판단"]
    end

    subgraph Common["공통"]
        Toast["ToastManager<br/>.toast()"]
        ArtworkView
    end

    subgraph System["시스템 / 외부"]
        AVAudioPlayer
        MPCenter["MPRemoteCommandCenter<br/>MPNowPlayingInfoCenter"]
        Docs[("Documents/*.mp3, m4a …")]
        Web[["파일 링크<br/>(웹 / 집 서버)"]]
        Navidrome[["음악 서버<br/>(Navidrome 등 Subsonic API)"]]
        NSURLSession[["iOS 백그라운드 다운로드<br/>(nsurlsessiond)"]]
    end

    MainScreen --> LibraryView & MiniPlayerView & NowPlayingView
    LibraryView -- "NavigationLink(Route.download)" --> DownloadHome
    DownloadHome --> LinkView & SubsonicViews

    LibraryView & MiniPlayerView & NowPlayingView -. "@Environment" .-> MusicPlayer
    MusicPlayer --> AVAudioPlayer
    MusicPlayer --> RemoteControl --> MPCenter
    MusicPlayer -- reloadLibrary --> MusicLibrary
    MusicLibrary --> Docs

    LinkView --> DownloadSource --> Web
    LinkView -- enqueue --> DownloadManager
    SubsonicViews --> SubsonicAccount --> SubsonicClient --> Navidrome
    SubsonicViews -- "enqueue(rest/download)" --> DownloadManager
    DownloadManager --> NSURLSession --> Web
    DownloadManager --> AudioFormat
    DownloadManager -- importFile --> MusicLibrary
    AppDelegate -.-> DownloadManager
    MainScreen -- "libraryRevision 바뀌면 reloadLibrary" --> MusicPlayer

    DownloadManager & MusicPlayer -.-> Toast
```

**의존 방향 규칙**
- 화면 → 모델 방향으로만 참조한다. 모델(`MusicPlayer`, `DownloadManager`)은 SwiftUI 뷰를 모른다.
- 플레이어와 다운로드는 서로 직접 참조하지 않는다. **둘 사이의 접점은 `MusicLibrary`(Documents 폴더) 하나뿐**이다.
  다운로드가 파일을 폴더에 넣으면 `DownloadManager.libraryRevision`이 1 오르고, `MainScreen`이 이를 보고
  `player.reloadLibrary()`를 부른다 (재생 중인 곡은 유지).

---

## 2. 화면 구성

```mermaid
flowchart LR
    Lib["라이브러리<br/>(LibraryView)"] -- "↓ 버튼" --> Home["음악 받기<br/>(DownloadHomeView)"]
    Home --> DL["링크로 받기<br/>(LinkDownloadView)"]
    Home --> Srv["내 음악 서버<br/>아티스트 → 앨범 → 곡, 검색<br/>(SubsonicBrowserView)"]
    Srv -- "⚙︎ / 서버 없음" --> Set["서버 등록<br/>(SubsonicSettingsView)"]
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

곡 정보는 파일의 태그(mp3 ID3, m4a 메타데이터: 제목/아티스트/앨범아트)를 우선 사용하고, 없으면 파일 이름을 쓴다.
곡의 `id`는 파일 URL이라서 목록을 다시 불러와도 재생 중인 곡이 그대로 유지된다.

---

## 4. 다운로드 흐름 (링크로 받기)

```mermaid
sequenceDiagram
    actor U as 사용자
    participant V as LinkDownloadView
    participant Src as DirectLinkSource
    participant M as DownloadManager
    participant OS as iOS 백그라운드 세션
    participant L as MusicLibrary

    U->>V: 링크 붙여넣기 / 확인
    V->>Src: resolve(url)
    Src->>Src: HEAD 요청 → 형식·크기·이름<br/>(웹페이지면 여기서 거절, HEAD 미지원이면 주소로 추정)
    Src-->>V: DownloadCandidate
    U->>V: 받기
    V->>M: enqueue(candidate)
    M->>OS: downloadTask (taskDescription에 id·정보 JSON)
    Note over OS: 앱을 내리거나 앱이 종료돼도 계속 받음
    OS-->>M: 진행률 (1% 단위로 화면 갱신)
    OS-->>M: 완료 → 파일 앞부분으로 형식 판단(AudioFormat.sniff),<br/>맞는 확장자로 임시 폴더에 옮김
    M->>M: AVURLAsset으로 재생 가능한지 검사
    M->>L: importFile(태그 제목 또는 파일 이름) → Documents/제목.확장자
    M-->>V: state = .completed, libraryRevision += 1
```

**앱이 종료된 상태에서 끝난 경우**: 시스템이 앱을 백그라운드로 다시 실행하고
`AppDelegate.handleEventsForBackgroundURLSession` → `DownloadManager`가 같은 세션에 다시 연결해 완료 이벤트를 받는다.
저장까지 끝낸 뒤 시스템이 준 완료 콜백을 부른다. (사용자가 앱 전환기에서 위로 쓸어 강제 종료하면 iOS가 다운로드를 취소한다)

**목록 한 줄(`DownloadItem.State`)과 화면**

| state | 표시 |
|---|---|
| `.downloading(progress)` | 진행률 바 + % · 받은 크기 (크기를 모르면 받은 크기만) |
| `.importing` | "파일 확인 중…" |
| `.completed(fileURL)` | "라이브러리에 추가됨" + **재생** 버튼 |
| `.failed(message)` | 이유 + **다시** 버튼 |

왼쪽으로 밀면 취소(받는 중) / 지우기(끝난 것). 라이브러리에 들어간 파일은 지우지 않는다.

**거절하는 경우**: http/https가 아닌 주소, HEAD 응답이 웹페이지·JSON·이미지, 받은 내용이 HTML,
형식을 알 수 없거나 재생할 수 없는 파일(opus/webm 등), HTTP 오류 응답.

---

## 5. 코드 지도

```
Pandol/
├── App/
│   ├── PandolApp.swift                  @main. WindowGroup { MainScreen() }, AppDelegate 연결
│   ├── AppDelegate.swift             백그라운드 다운로드 완료로 앱이 깨어날 때 세션 재연결
│   └── MainScreen.swift              Route enum, NavigationStack, 미니플레이어(safeAreaInset), 플레이어 시트,
│                                     MusicPlayer·DownloadManager를 environment로 주입, .toast(),
│                                     다운로드가 들어오면 라이브러리 새로고침
│
├── Player/
│   ├── Track.swift                   곡 모델 (url = id, title, artist, artwork)
│   ├── PlayMode.swift                반복 모드 enum (title, symbolName, next)
│   ├── MusicLibrary.swift            Documents 폴더 담당 (파일 앱의 "판돌이" 폴더)
│   │                                   migrateLegacyFolder : 예전 ypl_music 폴더의 파일을 Documents로 꺼냄
│   │                                   supportedExtensions : mp3, m4a, aac, wav, aif, aiff
│   │                                   loadTracks()  : 음악 파일 목록 + 태그 읽기, 제목순 정렬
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
├── Download/
│   ├── DownloadSource.swift          직접 링크 출처
│   │                                   DownloadCandidate (받을 파일 정보, sourceID), DownloadError (사용자용 메시지)
│   │                                   DirectLinkSource : HEAD로 형식·크기·이름 확인
│   ├── DownloadManager.swift         백그라운드 URLSession, 다운로드 목록(DownloadItem), 검사·저장
│   │                                   enqueue / remove / retry / clearFinished, item(sourceID:), libraryRevision
│   │                                   SessionDelegate : 받은 파일을 콜백 안에서 바로 옮김
│   ├── AudioFormat.swift             이름 · MIME · 파일 앞 16바이트(ID3, ftyp, RIFF …)로 확장자 판단
│   ├── DownloadHomeView.swift        음악 받기 진입 화면 (내 음악 서버 / 링크로 받기 + 다운로드 목록)
│   ├── LinkDownloadView.swift        링크 입력 → 파일 확인 → 받기, CandidateRow
│   └── DownloadListSection.swift     다운로드 목록 섹션 + DownloadRow (두 화면 공용), MusicPlayer.play(fileAt:)
│
├── Subsonic/                         내 음악 서버 (Navidrome · Gonic 등 Subsonic API)
│   ├── SubsonicModels.swift          서버(인증 방식 포함)/아티스트/앨범/곡 모델, 응답 봉투. id는 문자열·숫자 모두 받음
│   ├── SubsonicClient.swift          ping, artists, albums(ofArtist:), songs(inAlbum:), search, coverArtURL,
│   │                                   downloadCandidate(for:) → 항상 rest/download(원본). 타임아웃 30초
│   ├── SubsonicAccount.swift         등록한 서버 (UserDefaults) + 비밀번호 또는 API 키 (Keychain), client
│   └── Views/
│       ├── SubsonicSettingsView.swift   주소, 비밀번호/API 키 로그인, 연결 테스트, 저장, 연결 해제
│       └── SubsonicBrowserView.swift    아티스트 목록 + 검색 → SubsonicArtistView → SubsonicAlbumView
│                                          SongRow 상태: 받기 / 진행 링 / 받음 ✓ / 실패 / 재생 불가(flac 등)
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

### 내 음악 서버 (Subsonic) 메모
- 인증은 설정 화면에서 두 방식 중 고른다 (`SubsonicServer.auth`). 공통 파라미터는 `v=1.16.1`, `c=Pandol`, `f=json`.
  - 비밀번호: 요청마다 새 salt `s`, `t = md5(비밀번호 + s)`, `u`. 비밀번호 자체는 보내지 않는다.
    (LDAP 계정처럼 토큰을 못 쓰는 서버는 오류 41)
  - API 키: OpenSubsonic `apiKey` 확장. `apiKey`만 보내고 `u`·`t`·`s`·`p`는 보내지 않는다 (같이 보내면 오류 43, 키가 틀리면 44).
    Navidrome은 웹 화면의 "Players & API keys"에서 키를 만들고 취소한다. Navidrome 문서가 권장하는 방식.
  - 비밀번호나 키는 Keychain에 둔다. 비밀번호 방식의 Keychain 이름(`아이디@주소`)은 예전과 같아서, 인증 방식이 없던
    예전 저장값은 업데이트 뒤에도 비밀번호 방식으로 그대로 읽힌다. API 키는 `apikey@주소`.
- 집 서버는 라즈베리파이 3(램 1GB) + Navidrome(또는 Gonic), **실시간 변환 끔**이 전제다.
  그래서 곡은 항상 `rest/download`로 **원본 그대로** 받고, `stream`·`format`·`maxBitRate`는 쓰지 않는다.
  iOS가 못 읽는 원본(flac, opus, ogg …)은 받기 버튼을 막고 "재생할 수 없어요"로 표시한다.
- "받음" 표시: 이번 실행의 다운로드 목록(`sourceID = "subsonic:곡id"`)이 우선이고, 없으면 라이브러리에
  제목·아티스트가 같은 곡이 있는지로 판단한다 (파일에 서버 id를 따로 기록하지 않음).
- 첫 스캔 중인 서버는 아티스트 목록이 비어 올 수 있어, 빈 화면에 "당겨서 새로고침" 안내를 띄운다.
- 앨범아트 주소는 클라이언트마다 고정 salt를 써서 화면이 다시 그려져도 같은 주소(캐시)가 되게 한다.

---

## 6. 프로젝트 설정 메모
- 최소 iOS 17.0, Swift 5 모드.
- Xcode 프로젝트는 **폴더 동기화 그룹** 방식이다. `Pandol/` 아래에 파일을 추가하거나 옮기면 Xcode에 자동으로 반영되고, `project.pbxproj`는 고칠 필요가 없다 (Xcode 16 이상 필요).
- 앱 진입점은 SwiftUI `App`이다. `AppDelegate`는 백그라운드 다운로드 콜백 하나만 받는다 (SceneDelegate 없음).
- Info.plist: 백그라운드 오디오, 파일 앱 공유(`UIFileSharingEnabled`).
  ATS는 `NSAllowsLocalNetworking`만 켜져 있다: 집 서버(192.168.x.x, .local) http는 되고, 인터넷 주소는 https만 된다.
