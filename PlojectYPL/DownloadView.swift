//
//  DownloadView.swift
//  PlojectYPL
//
//  Created by 위대연 on 7/8/26.
//

import SwiftUI

// 뭐 다국어 할것도 아닌데 굳이 필요할까 싶기도한데
struct PublicText {
    static let audioExtText: String = "오디오 추출"
    static let downloadText: String = "Download"
}

struct DownloadView: View {
    @State var serverURL: String = "http://192.168.0.33:3000"
    @State var mediaURL: String = ""
    @State var mediaThumbnail: ThumbnailResponse? // = .init(jobId: "", title: "test-title", author: "test-author", imageURL: "")
    @State var isLoading: Bool = false
    
    @State var downloadButtonText: String = PublicText.audioExtText
    @State var disabledDownBtn: Bool = false
    
    @State private var pollingManager = PollingManager()
    
    
    @StateObject private var downloadManager = DownloadManager.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8, content: {
            HStack {
                Text("Server URL:")
                URLTextFieldView(
                    text: $serverURL,
                    placeholder: " http://localhost:port")
            }
            .padding(.all, 8)
            
            HStack {
                Text("media URL:")
                URLTextFieldView(
                    text: $mediaURL,
                    placeholder: " https://example.com/watch?")
            }
            .padding(.all, 8)
            
            HStack(alignment: .center) {
                Spacer()
                MenuButton(text: "톳메테스트") {
                    ToastManager.shared.show("토스트 메시지 테스트입니다!")
                }
                MenuButton(text: "검색", action: searchButtonAction)
            }
            
            if let thumbnail = mediaThumbnail {
                VStack(alignment: .leading, spacing: 8) {
                    // TODO: downloader에 리스트로 다운받는 기능이 있는거 같던데 나중에 변경하기 쉽게 해두자
                    DownloadInfoView(thumbnail: thumbnail)
                    HStack {
                        Spacer()
                        MenuButton(
                            text: downloadButtonText,
                            action: downloadButtonAction
                        )
                        .disabled(disabledDownBtn)
                    }// download button
                    
                    if downloadButtonText == PublicText.downloadText
                        && downloadManager.downloaded != 1 {
                        ProgressView(value: downloadManager.downloadProgress)
                            .padding(8)
                        // 다운로드 진행률
                    }
                    
                    if downloadManager.downloaded == 1 {
                        Text("다운로드 완료")
                    } // 다운완료
                }
                .padding(.top, 16)
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
                //.background(Color.brown)
            }

            Spacer()
        })// vstack
        .overlay {
            if isLoading {
                ProgressView()
                    .controlSize(.large)
            }
        }
    }// body
    
    
    func searchButtonAction() {
        print("call search")
        
        self.mediaThumbnail = nil
        self.isLoading = true
        
        // TODO: 각각 URL 검사시 안될경우 해당 부분 알려주기
        guard let serverURL = URL(string: self.serverURL) else {
            print("error > invalid url : \(self.serverURL)")
            self.isLoading = false
            return
        }
        guard let mediaURL = URL(string: self.mediaURL) else {
            print("error > invalid url : \(self.mediaURL)")
            self.isLoading = false
            return
        }
        
        downloadManager.baseURL = serverURL
        
        Task {
            do {
                let response = try await downloadManager.getThumbnail(from: mediaURL)
                print(response)
                
                DispatchQueue.main.async {
                    self.mediaThumbnail = response
                    self.isLoading = false
                }
            } catch {
                ToastManager.shared.show("network error", duration: 3)
                
                print(error)
                DispatchQueue.main.async {
                    self.isLoading = false
                }
            }
        }// task
    }// search button action
    
    func downloadButtonOnOffSet(isOn: Bool){
        if isOn {
            DispatchQueue.main.async {
                self.isLoading = false
                self.disabledDownBtn = false
            }
        } else {
            DispatchQueue.main.async {
                self.isLoading = true
                self.disabledDownBtn = true
            }
        }
    }
    
    func requestAudioExtraction(jobId: String) {
        downloadButtonOnOffSet(isOn: false)
        
        let manager = DownloadManager.shared
        Task {
            do {
                let response = try await manager.postAudioExtractionRequest(jobId: jobId)
                
                guard let statusCode = response.statusCode else {
                    print("err?")
                    downloadButtonOnOffSet(isOn: true)
                    return
                }
                
                print("requestAudioExtractionAction: \(statusCode)")
                
                if !(200 ... 299).contains(statusCode) {
                    ToastManager.shared.show("변환 요청에 실패했습니다.")
                    downloadButtonOnOffSet(isOn: true)
                    return
                }
                
            } catch {
                print(error)
            }
        }// Task
    }
    
    func startDownload(jobId: String, fileName: String) {
        let manager = DownloadManager.shared
        manager.startDownload(jobId: jobId, fileName: fileName)
        
    }
    
    func downloadButtonAction() {
        guard let jobId = mediaThumbnail?.jobId else {
            return
        }
        
        // TODO: 나중에 그냥 모드로 enum 만들어서 제어하자
        switch downloadButtonText {
        case PublicText.audioExtText:
            self.requestAudioExtraction(jobId: jobId)
            DispatchQueue.main.asyncAfter(deadline: .now() + 2){
                pollingState(jobId: jobId)
            }
            return

        case PublicText.downloadText:
            self.startDownload(
                jobId: jobId,
                fileName: mediaThumbnail?.title ?? "temp")
            return
            
        default: break;
        }
    }
    
    func pollingState(jobId: String) {
        pollingManager.start(interval: 2) {
            print("polling...")
           let state = try? await DownloadManager.shared.getState(from: jobId)
            guard let stateNumber = state?.state else {
                return
            }
            
            switch stateNumber {
            case DownloadStateNumber.SEARCH.rawValue:
                print("검색중")
                return
            case DownloadStateNumber.FAILE.rawValue:
                
                pollingManager.stop()
                ToastManager.shared.show("오디오 변환 작업이 실패했습니다.", duration: 3)
                
                downloadButtonOnOffSet(isOn: true)
                
                print("변환 작업 실패...")
                return
                
            case DownloadStateNumber.DOWNLOADING.rawValue:
                // 작업중 ~
                print("작업중...")
                return
                
            case DownloadStateNumber.DOWNLOADED.rawValue:
                // 작업 완료 ~
                pollingManager.stop()
                ToastManager.shared.show("변환작업 완료")
                
                DispatchQueue.main.async {
                    self.downloadButtonText = PublicText.downloadText
                }
                downloadButtonOnOffSet(isOn: true)
                
                print("다운로드 가능!")
                return
                
            default: return;
                
            }
            
        }// pollingManager
    }
}

#Preview {
    DownloadView()
}
