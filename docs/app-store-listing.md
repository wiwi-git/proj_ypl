# App Store 등록 문구 (판돌이 1.1)

App Store Connect에 칸별로 그대로 붙여 넣을 문구. 코드 블록 안의 글을 복사하면 된다.
앱은 **Subsonic 호환 서버 클라이언트 + 로컬 음악 플레이어**로 소개한다.
특정 영상·음원 서비스 이름은 쓰지 않는다 (앱에 그런 기능이 없고, 콘텐츠는 사용자가 운영하는 서버에서 온다).

| 항목 | 값 |
|---|---|
| 번들 ID | dev.duse.pandol |
| SKU (아무 값, 바꿀 수 없음) | pandol-ios |
| 기본 언어 | 한국어 |
| 버전 | 1.1 (빌드 3). 1.0은 빌드 0.0.1(2)로 출시했고, 1.1부터 스토어 버전과 빌드 버전을 맞춘다 |

---

## 1. 앱 정보 (App Information)

**이름** (30자 이내)
```
판돌이 - 내 음악 서버 플레이어
```

**부제** (30자 이내)
```
Subsonic·Navidrome 서버 음악 받기
```

| 항목 | 값 |
|---|---|
| 기본 카테고리 | 음악 |
| 보조 카테고리 | 유틸리티 |
| 콘텐츠 권한 | "타사 콘텐츠를 포함·표시·접근합니까?" → **예**, "필요한 권한이 있습니까?" → **예** (사용자가 권한을 가진 자기 서버·파일의 음악만 재생) |
| 연령 등급 | 설문 전부 "없음" / "아니요" → 4+ (웹 브라우저 기능 없음, 사용자 간 소통 없음) |

## 2. 가격 및 배포

| 항목 | 값 |
|---|---|
| 가격 | 무료 (0원) |
| 판매 국가 | 전체 또는 대한민국만 |

## 3. 앱 개인정보 보호 (App Privacy)

**개인정보 처리방침 URL**
```
https://wiwi.notion.site/Privacy-Policy-43817e31fd978162bf71cdeac1e4b1ab
```

- 데이터 수집 질문: **"아니요, 이 앱에서 데이터를 수집하지 않습니다"**
- 근거: 개발자 서버가 없고, 분석·광고·추적 SDK가 없다. 서버 주소·계정은 기기 안(UserDefaults·키체인)에만 저장되고, 사용자가 입력한 서버로만 전송된다. 앱에 포함된 `PrivacyInfo.xcprivacy`와 내용이 같다.

---

## 4. 버전 정보 (iOS 앱 1.1)

**이 버전의 새로운 기능** (4000자 이내, 1.1)
```
· iPhone Duo를 펼치면 재생 화면이 LP와 조작부를 나란히 보여줍니다
· 내 음악 서버에 API 키로 로그인할 수 있습니다. Navidrome 웹 화면의 "Players & API keys"에서 만든 키를 붙여 넣으면 비밀번호를 기기에 저장하지 않아도 됩니다.
· 기존 아이디·비밀번호 로그인도 그대로 쓸 수 있습니다.
· 로그인 오류 안내를 더 자세하게 바꿨습니다.
```

**프로모션 텍스트** (170자 이내, 심사 없이 언제든 수정 가능)
```
내 음악 서버에 있는 곡을 골라 휴대폰에 받아두고, 인터넷이 없어도 LP판 느낌의 플레이어로 들어보세요.
```

**설명** (4000자 이내)
```
판돌이는 내가 운영하는 음악 서버에 연결해 곡을 받아 듣는 음악 플레이어입니다.
좋아하는 곡을 휴대폰에 담아 두고, 레코드판을 올려놓듯 재생해 보세요.

■ 내 음악 서버 연결
· Subsonic API를 지원하는 서버(Navidrome, Airsonic, Gonic 등)에 연결
· 아티스트 → 앨범 → 곡 순서로 둘러보고, 검색으로 바로 찾기
· 원하는 곡만 골라 휴대폰에 저장, 앨범은 한 번에 모두 받기
· 받은 곡은 인터넷 없이도 재생
· 집 와이파이에 있는 서버(라즈베리파이, NAS 등)도 연결 가능
· 아이디·비밀번호 또는 API 키로 로그인
· 비밀번호와 API 키는 기기의 키체인에만 저장

■ 파일 링크로 받기
· mp3, m4a, aac, wav, aiff 파일 주소를 붙여 넣으면 바로 저장
· 받기 전에 제목·형식·크기를 미리 확인
· 앱을 내려도 다운로드는 계속

■ LP판 플레이어
· 레코드판과 톤암이 돌아가는 재생 화면
· 잠금 화면, 제어 센터, 이어폰 버튼으로 조작
· 백그라운드 재생, 전체 반복과 한 곡 반복

■ 내 레코드 정리
· 곡 제목과 아티스트를 원하는 대로 수정
· 필요 없는 곡은 밀어서 삭제
· 파일 앱의 "판돌이" 폴더에 음악 파일을 넣으면 바로 목록에 나타남

※ 판돌이는 음악을 제공하지 않습니다. 사용자가 직접 운영하거나 이용 권한이 있는 서버와 파일의 음악을 재생합니다.
```

**키워드** (100자 이내, 쉼표로 구분, 쉼표 뒤 띄어쓰기 없음)
```
subsonic,navidrome,airsonic,gonic,음악서버,음악플레이어,mp3,오프라인,nas,라즈베리파이,셀프호스팅,LP,레코드
```

**지원 URL** (문의 이메일이 있는 처리방침 페이지를 같이 사용)
```
https://wiwi.notion.site/Privacy-Policy-43817e31fd978162bf71cdeac1e4b1ab
```

**마케팅 URL**: 비워 둠 (선택)

**저작권**
```
2026 위대연
```

**이 버전의 새로운 기능**: 첫 버전은 입력 칸이 없음.

## 5. 스크린샷

`screenshots/` 폴더에 네 가지 크기로 있다. 순서대로 올린다.

| 칸 | 폴더 | 크기 |
|---|---|---|
| iPhone 6.9형 | `screenshots/6.9인치/` | 1320×2868 |
| iPhone 6.3형 (15.5cm·15.9cm) | `screenshots/6.3인치/` | 1206×2622 |
| iPhone Duo 바깥 화면 (접힘) | `screenshots/듀오-접힘/` | 1398×2034 |
| iPhone Duo 안쪽 화면 (펼침, 가로) | `screenshots/듀오-펼침/` | 2853×2007 |

듀오 두 벌은 iPhone Duo 시뮬레이터(iOS 27.3)에서 `xcrun simctl io <기기> screenshot --display=1`(바깥)·`--display=3`(안쪽)으로 원본 해상도 그대로 찍고 알파를 뺐다. 펼친 화면의 재생 화면은 LP와 조작부가 좌우로 놓인다.

1. 내 레코드 목록
2. LP 재생 화면
3. 음악 서버 앨범 화면
4. 링크로 받기

## 6. 빌드 업로드 뒤

- **수출 규정(암호화)**: 빌드 설정에 `ITSAppUsesNonExemptEncryption = NO`가 들어 있어 질문이 나오지 않는다.
  근거: 앱이 직접 암호화를 구현하지 않는다. https는 iOS가 제공하는 것이라 면제 대상이고, 집 서버용 http(로컬 네트워크)는 암호화가 없다. 비밀번호 토큰의 MD5는 Subsonic 인증 규격이라 해당 없음.

---

## 7. 앱 심사 정보 (App Review Information)

| 항목 | 값 |
|---|---|
| 로그인 필요 | **체크 안 함** (계정 없이 샘플 곡으로 바로 쓸 수 있음. 서버 접속 정보는 아래 메모에 있음) |
| 연락처 이름·전화·이메일 | 직접 입력 (심사관만 보는 정보) |

**메모** (심사관이 실제로 연결해 볼 수 있게 공개 데모 서버를 안내한다)
> 2026-12-19 확인: demo.navidrome.org (Navidrome 0.65.0, demo/demo) 비밀번호 방식 접속·아티스트 목록 정상. 제출 직전에 한 번 더 확인할 것.
> API 키는 공개 계정이라 누구나 지우거나 바꿀 수 있으므로 심사 안내에 넣지 않는다.

```
판돌이 is a client for self-hosted music servers that implement the Subsonic API
(Navidrome, Airsonic, Gonic, etc.). The app does not provide or stream any music
catalog of its own; users connect to their own server or play files they own.

How to test:
1. Launch the app. Two sample songs (created by the developer) are already in the list
   ("내 레코드", My records). Tap one to play.
2. Tap the download button (top right) → "내 음악 서버" (My music server).
3. Enter the public Navidrome demo server. Keep the login method "비밀번호" (Password),
   which is the default (the other option, "API 키", is for users' own servers):
     서버 주소 (Server): https://demo.navidrome.org
     아이디 (Username): demo
     비밀번호 (Password): demo
   Tap "연결 테스트" (Test connection), then "저장" (Save).
4. Browse an artist → album → tap the download button next to a song.
   The song appears in the main list and can be played offline.
5. "링크로 받기" (Download from link) accepts a direct audio file URL, e.g.
     https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3
6. Swipe a song in the main list to edit its title/artist or delete it.

Local network access is requested only to reach a server on the user's home Wi-Fi
(e.g., a Raspberry Pi or NAS).
```

---

## 영어 현지화: 넣지 않음

영어(미국) 현지화는 추가하지 않는다. 한국어 이름 하나로 모든 나라에 출시된다.
영어 이름(Pandori, Pandol, Spinpan, 판돌이)은 설명을 붙여도 모두 "이미 사용 중"으로 막혔다.
