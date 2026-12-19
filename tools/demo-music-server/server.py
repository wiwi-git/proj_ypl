"""스크린샷·심사 테스트용 초간단 Subsonic 호환 서버 (파이썬 표준 라이브러리 + ffprobe/ffmpeg).

library/ 폴더의 mp3·m4a 태그(제목·아티스트·앨범·트랙)를 읽어 목록을 만든다.
앱이 쓰는 API만 구현: ping, getArtists, getArtist, getAlbum, search3, getCoverArt, download(stream)

    python3 server.py                # 0.0.0.0:4533, 아이디 판돌이 / 비밀번호 demo
    python3 server.py --port 4600 --user me --password secret
    python3 server.py --api-key demo-key   # API 키 로그인(OpenSubsonic apiKey)도 받기

앱에서는 서버 주소를 http://localhost:4533 (시뮬레이터) 또는 http://<맥 IP>:4533 (같은 와이파이의 iPhone)로 넣는다.
"""
import argparse, hashlib, json, mimetypes, os, subprocess, sys
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler
from urllib.parse import urlparse, parse_qs

HERE = os.path.dirname(os.path.abspath(__file__))
LIBRARY = os.path.join(HERE, "library")
COVERS = os.path.join(HERE, ".covers")
AUDIO_EXT = {".mp3": "audio/mpeg", ".m4a": "audio/mp4", ".aac": "audio/aac", ".wav": "audio/wav", ".aiff": "audio/aiff"}
COVER_COLORS = [("0x1E2A78", "0xFF6F91"), ("0xF7971E", "0xFFD200"), ("0x0F2027", "0x2C5364"), ("0x614385", "0x516395")]


def probe(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration:format_tags:stream=codec_type",
                          "-of", "json", path], capture_output=True, text=True).stdout
    data = json.loads(out or "{}")
    tags = {k.lower(): v for k, v in data.get("format", {}).get("tags", {}).items()}
    has_art = any(s.get("codec_type") == "video" for s in data.get("streams", []))
    return tags, float(data.get("format", {}).get("duration", 0)), has_art


def build_library():
    os.makedirs(COVERS, exist_ok=True)
    artists, albums, songs = {}, {}, []
    files = sorted(f for f in os.listdir(LIBRARY) if os.path.splitext(f)[1].lower() in AUDIO_EXT)
    for f in files:
        path = os.path.join(LIBRARY, f)
        stem, ext = os.path.splitext(f)
        tags, duration, has_art = probe(path)
        artist = tags.get("artist") or "알 수 없는 아티스트"
        album = tags.get("album") or f"{artist} 싱글"
        artist_id = artists.setdefault(artist, {"id": f"ar{len(artists) + 1}", "name": artist})["id"]
        key = (artist, album)
        if key not in albums:
            album_id = f"al{len(albums) + 1}"
            cover = os.path.join(COVERS, album_id + ".png")
            if has_art:  # 곡에 든 커버를 앨범 커버로
                subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-map", "0:v", "-frames:v", "1", cover])
            if not os.path.exists(cover):  # 없으면 그라데이션
                c0, c1 = COVER_COLORS[len(albums) % len(COVER_COLORS)]
                subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i",
                                f"gradients=s=600x600:c0={c0}:c1={c1}:d=1", "-frames:v", "1", cover])
            albums[key] = {"id": album_id, "name": album, "artist": artist, "artistId": artist_id,
                           "coverArt": album_id, "songCount": 0, "duration": 0}
        al = albums[key]
        al["songCount"] += 1
        al["duration"] += int(duration)
        track = tags.get("track", "").split("/")[0]
        songs.append({"id": f"so{len(songs) + 1}", "title": tags.get("title") or stem, "artist": artist,
                      "artistId": artist_id, "album": album, "albumId": al["id"], "parent": al["id"],
                      "track": int(track) if track.isdigit() else al["songCount"], "duration": int(duration),
                      "size": os.path.getsize(path), "suffix": ext[1:].lower(), "contentType": AUDIO_EXT[ext.lower()],
                      "coverArt": al["id"], "isDir": False, "type": "music", "_path": path})
    album_list = list(albums.values())
    artist_list = []
    for a in artists.values():
        mine = [al for al in album_list if al["artistId"] == a["id"]]
        artist_list.append({**a, "albumCount": len(mine), "coverArt": mine[0]["coverArt"]})
    return artist_list, album_list, songs


def public(song):
    return {k: v for k, v in song.items() if not k.startswith("_")}


class Handler(BaseHTTPRequestHandler):
    server_version = "PandolDemo/1.0"

    def log_message(self, fmt, *args):
        sys.stderr.write("%s %s\n" % (self.command, self.path.split("?")[0]))

    def send_json(self, payload, status="ok"):
        body = json.dumps({"subsonic-response": {"status": status, "version": "1.16.1", "type": "pandori-demo",
                                                 **payload}}, ensure_ascii=False).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def fail(self, code, message):
        self.send_json({"error": {"code": code, "message": message}}, status="failed")

    def send_file(self, path, content_type, download_name=None):
        size = os.path.getsize(path)
        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(size))
        if download_name:
            from urllib.parse import quote
            self.send_header("Content-Disposition", f"attachment; filename*=UTF-8''{quote(download_name)}")
        self.end_headers()
        if self.command != "HEAD":
            with open(path, "rb") as f:
                while chunk := f.read(65536):
                    self.wfile.write(chunk)

    def authorized(self, q):
        user, cfg = q.get("u", ""), self.server.cfg
        if not user:
            return False
        if "t" in q and "s" in q:
            return user == cfg.user and hashlib.md5((cfg.password + q["s"]).encode()).hexdigest() == q["t"].lower()
        p = q.get("p", "")
        if p.startswith("enc:"):
            p = bytes.fromhex(p[4:]).decode(errors="replace")
        return user == cfg.user and p == cfg.password

    def do_HEAD(self):
        self.do_GET()

    def do_GET(self):
        url = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(url.query).items()}
        name = url.path.rsplit("/", 1)[-1].removesuffix(".view")
        if not url.path.startswith("/rest/"):
            return self.send_error(404)
        if "apiKey" in q:
            # OpenSubsonic apiKeyAuthentication: 다른 인증 파라미터와 같이 오면 43, 키가 틀리면 44
            if any(k in q for k in ("u", "p", "t", "s")):
                return self.fail(43, "Multiple conflicting authentication mechanisms provided")
            if not self.server.cfg.api_key:
                return self.fail(42, "Provided authentication mechanism not supported")
            if q["apiKey"] != self.server.cfg.api_key:
                return self.fail(44, "Invalid API key")
        else:
            if "u" not in q:
                return self.fail(10, "Required parameter is missing")
            if not self.authorized(q):
                return self.fail(40, "Wrong username or password")

        artists, albums, songs = self.server.library
        if name == "ping":
            return self.send_json({})
        if name == "getArtists":
            groups = {}
            for a in sorted(artists, key=lambda a: a["name"].lower()):
                groups.setdefault(a["name"][0].upper(), []).append(a)
            return self.send_json({"artists": {"ignoredArticles": "",
                                               "index": [{"name": k, "artist": v} for k, v in groups.items()]}})
        if name == "getArtist":
            a = next((a for a in artists if a["id"] == q.get("id")), None)
            if not a:
                return self.fail(70, "Artist not found")
            return self.send_json({"artist": {**a, "album": [al for al in albums if al["artistId"] == a["id"]]}})
        if name == "getAlbum":
            al = next((al for al in albums if al["id"] == q.get("id")), None)
            if not al:
                return self.fail(70, "Album not found")
            tracks = sorted((public(s) for s in songs if s["albumId"] == al["id"]), key=lambda s: s["track"])
            return self.send_json({"album": {**al, "song": tracks}})
        if name == "search3":
            term = q.get("query", "").strip().strip('"').lower()
            hit = lambda *xs: any(term in (x or "").lower() for x in xs)
            return self.send_json({"searchResult3": {
                "artist": [a for a in artists if hit(a["name"])][: int(q.get("artistCount", 20))],
                "album": [al for al in albums if hit(al["name"], al["artist"])][: int(q.get("albumCount", 20))],
                "song": [public(s) for s in songs if hit(s["title"], s["artist"], s["album"])][: int(q.get("songCount", 20))],
            }})
        if name == "getCoverArt":
            path = os.path.join(COVERS, os.path.basename(q.get("id", "")) + ".png")
            return self.send_file(path, "image/png") if os.path.exists(path) else self.send_error(404)
        if name in ("download", "stream"):
            s = next((s for s in songs if s["id"] == q.get("id")), None)
            if not s:
                return self.fail(70, "Song not found")
            return self.send_file(s["_path"], s["contentType"], os.path.basename(s["_path"]))
        return self.fail(0, f"Not implemented: {name}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--host", default="0.0.0.0")
    ap.add_argument("--port", type=int, default=4533)
    ap.add_argument("--user", default="판돌이")
    ap.add_argument("--password", default="demo")
    ap.add_argument("--api-key", default="", help="주면 이 API 키로도 로그인할 수 있다")
    cfg = ap.parse_args()
    server = ThreadingHTTPServer((cfg.host, cfg.port), Handler)
    server.cfg = cfg
    server.library = build_library()
    artists, albums, songs = server.library
    print(f"데모 서버: http://localhost:{cfg.port}  (아이디 {cfg.user} / 비밀번호 {cfg.password})")
    if cfg.api_key:
        print(f"  API 키: {cfg.api_key}")
    print(f"  아티스트 {len(artists)} · 앨범 {len(albums)} · 곡 {len(songs)}")
    for al in albums:
        print(f"  - {al['artist']} / {al['name']} ({al['songCount']}곡)")
    sys.stdout.flush()
    server.serve_forever()


if __name__ == "__main__":
    main()
