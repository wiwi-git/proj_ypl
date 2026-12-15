//
//  DownloadManager.swift
//  PlojectYPL
//
//  Created by 위대연 on 7/8/26.
//

import Foundation
import SwiftUI
protocol HttpResponse {
    var message: String? { get set }
    var statusCode: Int { get set }
}

//{
//    "statusCode": 200,
//    "message": "success",
//    "content": {
//        "jobId": "5ee3a3d9-f271-4cf7-a67a-d3cfeb552b82",
//        "title": "[MV] TAK - ‘ニャニャニャチュニャ (NNNCN)’ feat. Kotoha",
//        "author": "TAK / DORIDORI",
//        "thumbnail": "https://i.ytimg.com/vi/BgPBgTEvi08/hqdefault.jpg"
//    }
//}

struct Thumbnail: Codable {
    let jobId: String?
    let title: String?
    let author: String?
    let thumbnail: String?
}

struct ThumbnailResponse: HttpResponse, Decodable {
    var message: String?
    var statusCode: Int
    var content: Thumbnail?
}

struct DownloadState: Codable {
    var state: Int?
}

struct StateResponse: HttpResponse, Decodable {
    var message: String?
    var statusCode: Int
    let content: DownloadState?
}

struct AudioExtractionResponse: HttpResponse, Decodable {
    var message: String?
    var statusCode: Int
}

struct AudioExtractionRequest: Encodable {
    let jobId: String
}

struct DownloadRequest: Encodable {
    let jobId: String
}

enum DownloadStateNumber: Int {
    case SEARCH = 0
    case DOWNLOADING = 1
    case DOWNLOADED = 2
    case FAILE = 3
}

final class DownloadManager: NSObject, ObservableObject {
    static let shared : DownloadManager = .init()
    
    // 항상 바뀔 수 있으니 다운로드뷰에서 설정하고 사용하도록 하자
    var baseURL: URL = URL(string: "http://localhost:3000")! {
        didSet {
            print("baseURL: \(baseURL.absoluteString)")
        }
    }
    
    
    var downloadTask: URLSessionDownloadTask?
    @Published private(set) var downloadProgress: Double = 0
    @Published private(set) var downloaded = 0
    
    var downloadFileNames: [Int: String] = [:]
    
    private override init() {
        super.init()
    }
    
    private lazy var session: URLSession = {
        let configuration = URLSessionConfiguration.default
        return URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
    }()
    
    func get<Response: HttpResponse & Decodable>(
        url: URL,
        responseType: Response.Type
    ) async throws -> Response {
        
        print("get-\(url.absoluteString)")
        let (data, response) = try await URLSession.shared.data(from: url)
        
        guard let httpURLResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        
        //        try validate(response)
        var result = try JSONDecoder().decode(Response.self, from: data)
        result.statusCode = httpURLResponse.statusCode
        
        return result
    }
    
    func post<Request: Encodable, Response: HttpResponse & Decodable>(
        path: String,
        body: Request,
        responseType: Response.Type
    ) async throws -> Response {
        
        let url = baseURL.appendingPathComponent(path)
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpURLResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        
        let statusCode = httpURLResponse.statusCode
        
        //        try validate(response)
        
        var result = try JSONDecoder().decode(Response.self, from: data)
        result.statusCode = statusCode
        
        return result
    }
    
    // TODO: 우선 그냥 냅두고 나중에 에러코드 받아서 메시지 띄여주는걸로 변경 하자
    //    private func validate(_ response: URLResponse) throws {
    //        guard let response = response as? HTTPURLResponse,
    //              200...299 ~= response.statusCode else {
    //            throw URLError(.badServerResponse)
    //        }
    //    }
    
    func getThumbnail(from url: URL) async throws -> ThumbnailResponse {
        let path = baseURL
            .appending(path: "music-download/thumbnail")
            .appending(queryItems: [
                URLQueryItem(name: "url", value: url.absoluteString)
            ])
        
        print("getTitle : \(path)")
        
        Task {
            @MainActor in
            self.downloaded = 0
        }
        
        return try await self.get(
            url: path,
            responseType: ThumbnailResponse.self
        )
    }
    
    /**
     * - parameter : {String} jobId
     * - returns : {StatusResponse}
     * - note : state> SEARCH: 0,DOWNLOADING: 1,DOWNLOADED: 2,FAILE: 3,
     */
    func getState(from jobId: String) async throws -> StateResponse {
        let url = baseURL.appending(path: "/music-download/state")
        let path = url.appending(queryItems: [
            .init(name: "jobId", value: jobId)
        ])
        
        return try await self.get(
            url: path,
            responseType: StateResponse.self)
    }
    
    func postAudioExtractionRequest(jobId: String) async throws -> AudioExtractionResponse {
        let response = try await self.post(
            path: "/music-download/audio",
            body: AudioExtractionRequest(jobId: jobId),
            responseType: AudioExtractionResponse.self)
        return response
    }
    
    func startDownload(jobId: String, fileName: String) {
        // TODO: 이런 초기화 부분은 따로 함수로 만드는게 편할지도 모르겠다
        Task {
            @MainActor in
            self.downloadTask = nil
            self.downloadProgress = 0
            self.downloaded = 0
        }
        
        
        let url = baseURL.appendingPathComponent("/music-download/download")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONEncoder().encode(
            DownloadRequest(jobId: jobId)
        )
        let task = session.downloadTask(with: request)
        task.resume()
        
        self.downloadTask = task;
        self.downloadFileNames[task.taskIdentifier] = fileName
    }
}
extension DownloadManager: URLSessionDelegate {
    
    func urlSession( _ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL
    ) {
        print(location)
        // location은 임시파일
        
        let fileManager = FileManager.default
        let documentsUrl: URL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let filePath: URL = documentsUrl.appendingPathComponent("ypl_music")
        
        if !fileManager.fileExists(atPath: filePath.path) {
            do {
                try fileManager.createDirectory(atPath: filePath.path, withIntermediateDirectories: true, attributes: nil)
            } catch {
                print("error: Couldn't create document directory")
            }
        }
        var fileName = self.downloadFileNames[downloadTask.taskIdentifier] ?? ""
        
        if fileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            // 파일이름이 날라가는 상황이 생길 수 있으려나?
            let random = Int.random(in: 1...100)
            fileName = "temp_audio-\(random)"
        }
        
        print("fileName : \(fileName)")
        
        let destination = filePath.appendingPathComponent(fileName + ".mp3")
        do {
            try FileManager.default.moveItem(
                at: location,
                to: destination
            )
            print("destination: \(destination)")
            self.downloadFileNames.removeValue(forKey: downloadTask.taskIdentifier)
            try? FileManager.default.removeItem(at: location)
        } catch {
            print(error)
        }
        
        Task {
            @MainActor in
            self.downloaded = 1
            ToastManager.shared.show("downloaded: \(fileName)")
        }
        
    }
    
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        if let error {
            print(error)
            
            Task { @MainActor in
                // 굳이 이럴 필요까진 있으려나 모르겠으나 문제 생기면 지우자
                self.downloadTask = nil
                self.downloaded = 0
                self.downloadProgress = 0
                self.downloadFileNames.removeValue(forKey: task.taskIdentifier)
                ToastManager.shared.show("Fail")
            }
            
        } else {
            print("완료")
        }
    }
}

extension DownloadManager: URLSessionDownloadDelegate {
    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64) {
            
            //        guard let url = downloadTask.originalRequest?.url,
            //              let download = self.downloadTask else { return }
            
            Task {
                @MainActor in // 지피티 말로는 이렇게 따로 task로 빼서 해야한단다 예제로 본건 디스패치큐로 뺀건데 뭐가 다르지?
                self.downloadProgress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
            }
            /*
             그리고 DispatchQueue.main.async를 사용해도 동일한 목적을 달성할 수 있지만, 지금처럼 Swift Concurrency를 사용하고 있다면 Task { @MainActor in } 쪽이 더 일관된 설계야.
             DispatchQueue.main
             ↓
             GCD의 Main Queue
             
             MainActor
             ↓
             Swift Concurrency의 Actor
             
             
             사용 하는 구조자체가 다르다는데 잘 이해가는 설명은 아니다
             */
            
        }
}
