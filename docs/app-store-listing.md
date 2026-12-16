# App Store 등록 문구 (판돌이 0.0.1)

App Store Connect에 그대로 붙여 넣을 문구. 앱은 **Subsonic 호환 서버 클라이언트 + 로컬 음악 플레이어**로 소개한다.
특정 영상·음원 서비스 이름은 쓰지 않는다 (앱에 그런 기능이 없고, 콘텐츠는 사용자가 운영하는 서버에서 온다).

---

## 기본 정보

| 항목 | 값 |
|---|---|
| 앱 이름 (30자) | 판돌이 - 내 음악 서버 플레이어 |
| 홈 화면 이름 | 판돌이 |
| 부제 (30자) | Subsonic·Navidrome 서버 음악 받기 |
| 기본 카테고리 | 음악 |
| 보조 카테고리 | 유틸리티 |
| 연령 등급 | 4+ (모든 항목 "없음") |
| 가격 | 무료 |
| 저작권 | 2026 위대연 |

## 프로모션 텍스트 (170자, 심사 없이 수정 가능)

내 음악 서버에 있는 곡을 골라 휴대폰에 받아두고, 인터넷이 없어도 LP판 느낌의 플레이어로 들어보세요.

## 설명

판돌이는 내가 운영하는 음악 서버에 연결해 곡을 받아 듣는 음악 플레이어입니다.

■ 내 음악 서버 연결
· Subsonic API를 지원하는 서버(Navidrome, Airsonic, Gonic 등)에 연결
· 아티스트 → 앨범 → 곡 순서로 둘러보고, 검색으로 바로 찾기
· 원하는 곡만 골라 휴대폰에 저장 — 받은 곡은 오프라인에서도 재생
· 집 와이파이에 있는 서버(라즈베리파이·NAS 등)도 연결 가능
· 비밀번호는 기기의 키체인에만 저장

■ 파일 링크로 받기
· mp3, m4a, aac, wav, aiff 파일 주소를 붙여 넣으면 바로 저장
· 받기 전에 형식과 크기를 미리 확인
· 앱을 내려도 다운로드는 계속

■ 플레이어
· LP판과 톤암이 돌아가는 재생 화면
· 잠금화면·제어센터·이어폰 버튼으로 조작, 백그라운드 재생
· 전체 반복, 한 곡 반복
· 곡 제목·아티스트 수정, 삭제

■ 파일 앱 연동
· 파일 앱의 "판돌이" 폴더에 음악 파일을 넣으면 바로 목록에 나타납니다.

※ 이 앱은 음악을 제공하지 않습니다. 사용자가 직접 운영하거나 이용 권한이 있는 서버·파일의 음악을 재생합니다.

## 키워드 (100자, 쉼표 구분·띄어쓰기 없이)

subsonic,navidrome,airsonic,음악서버,음악플레이어,mp3,오프라인,nas,라즈베리파이,셀프호스팅,LP,플레이어

## URL

| 항목 | 값 |
|---|---|
| 지원 URL (필수) | https://wiwi.notion.site/Privacy-Policy-43817e31fd978162bf71cdeac1e4b1ab (처리방침 페이지에 문의 이메일이 있어 같은 주소 사용) |
| 개인정보 처리방침 URL (필수) | https://wiwi.notion.site/Privacy-Policy-43817e31fd978162bf71cdeac1e4b1ab |

## 앱 개인정보 (App Store Connect "앱 개인정보 보호" 항목)

- **데이터 수집: "수집하지 않음"**
- 근거: 개발자 서버가 없고, 분석·광고·추적 SDK가 없다. 서버 주소·계정은 기기 안(UserDefaults·키체인)에만 저장되고, 사용자가 입력한 서버로만 전송된다.
- 앱에 포함된 `PrivacyInfo.xcprivacy`와 내용이 같다.

## 수출 규정 (암호화)

- Info.plist에 `ITSAppUsesNonExemptEncryption = NO` 설정됨 → 업로드 때 질문 없음.
- 근거: 앱이 직접 암호화를 구현하지 않는다. https는 iOS가 제공하는 것이라 면제 대상이고, 집 서버용 http(로컬 네트워크)는 암호화 자체가 없다. 비밀번호 토큰의 MD5는 Subsonic 인증 규격이라 해당 없음.

---

## 심사 메모 (App Review Information → Notes)

> 심사관이 실제로 연결해 볼 수 있어야 한다. 집 서버는 외부에서 접속되지 않으므로 **공개 데모 서버**를 안내한다.
> 2026-12-16 확인: demo.navidrome.org (demo/demo) 접속·아티스트 목록 정상. 제출 직전에 한 번 더 확인할 것.

```
Pandori (판돌이) is a client for self-hosted music servers that implement the Subsonic API
(Navidrome, Airsonic, Gonic, etc.). The app does not provide or stream any music
catalog of its own; users connect to their own server or play files they own.

How to test:
1. Launch the app. Two sample songs (created by the developer) are already in the list.
   Tap one to play.
2. Tap the download button (top right) → "내 음악 서버" (My music server).
3. Enter the public Navidrome demo server:
     서버 주소 (Server): https://demo.navidrome.org
     아이디 (Username): demo
     비밀번호 (Password): demo
   Tap "연결 테스트" (Test connection), then "저장" (Save).
4. Browse an artist → album → tap the download button next to a song.
   The song appears in the main list ("내 레코드") and can be played offline.
5. "링크로 받기" (Download from link) accepts a direct audio file URL, e.g.
     https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3

Local network access is requested only to reach a server on the user's home Wi-Fi
(e.g., a Raspberry Pi or NAS).
```

## 스크린샷 (6.9형 필수: 1320×2868 또는 1290×2796)

권장 장면 — 화면에 특정 서비스 이름·로고가 보이지 않게 샘플 곡이나 직접 만든 곡으로 찍는다.
1. 내 레코드 목록 (샘플 곡)
2. LP 재생 화면
3. 음악 서버 연결 화면 (데모 서버 주소)
4. 서버 아티스트/앨범 둘러보기
5. 링크로 받기 + 다운로드 진행
