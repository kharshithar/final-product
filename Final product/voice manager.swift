//
//  voice manager.swift
//  Final product
//
//  Created by K.Harshitha Reddy on 22/4/2026.
//
import Speech
import AVFoundation
import SwiftUI
import Combine

class VoiceManager: ObservableObject {

    @Published var command: String = ""

    private var audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))

    func startListening() {
        SFSpeechRecognizer.requestAuthorization { status in
            guard status == .authorized else {
                print("Speech recognition not authorized")
                return
            }
            AVAudioApplication.requestRecordPermission { granted in
                guard granted else {
                    print("Microphone not authorized")
                    return
                }
                DispatchQueue.main.async {
                    self.startSession()
                }
            }
        }
    }

    private func startSession() {
        recognitionTask?.cancel()
        recognitionTask = nil

        let audioSession = AVAudioSession.sharedInstance()
        try? audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
        try? audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest = recognitionRequest,
              let recognizer = recognizer, recognizer.isAvailable else { return }

        recognitionRequest.shouldReportPartialResults = true

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            recognitionRequest.append(buffer)
        }

        audioEngine.prepare()
        try? audioEngine.start()

        recognitionTask = recognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            if let result = result {
                let text = result.bestTranscription.formattedString.lowercased()
                DispatchQueue.main.async {
                    self?.command = text
                }
            }
            if error != nil {
                self?.audioEngine.stop()
                inputNode.removeTap(onBus: 0)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    self?.startSession()
                }
            }
        }
    }

    func stopListening() {
        audioEngine.stop()
        recognitionRequest?.endAudio()
        audioEngine.inputNode.removeTap(onBus: 0)
    }
}
