import Foundation
import Speech
import AVFoundation
import Combine

@MainActor
final class VoiceInputService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var isRecording: Bool = false
    @Published private(set) var isSpeaking: Bool = false
    @Published var errorMessage: String?

    private let audioEngine = AVAudioEngine()
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale.current)
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Voice Dictation (SFSpeechRecognizer)

    func toggleRecording(onTranscription: @escaping (String) -> Void) {
        if isRecording {
            stopRecording()
        } else {
            startRecording(onTranscription: onTranscription)
        }
    }

    func startRecording(onTranscription: @escaping (String) -> Void) {
        errorMessage = nil
        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            Task { @MainActor in
                guard let self else { return }
                guard authStatus == .authorized else {
                    self.errorMessage = "Speech recognition permission is required for voice input."
                    return
                }
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    Task { @MainActor in
                        guard granted else {
                            self.errorMessage = "Microphone permission is required for voice input."
                            return
                        }
                        self.beginAudioCapture(onTranscription: onTranscription)
                    }
                }
            }
        }
    }

    func stopRecording() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        isRecording = false
    }

    private func beginAudioCapture(onTranscription: @escaping (String) -> Void) {
        stopRecording()
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            errorMessage = "Speech recognizer is not available right now."
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                request.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor in
                    guard let self else { return }
                    if let result {
                        onTranscription(result.bestTranscription.formattedString)
                    }
                    if error != nil || (result?.isFinal ?? false) {
                        self.stopRecording()
                    }
                }
            }
        } catch {
            stopRecording()
            errorMessage = "Could not start microphone: \(error.localizedDescription)"
        }
    }

    // MARK: - Read Aloud (AVSpeechSynthesizer)

    func toggleSpeak(_ text: String) {
        if isSpeaking {
            stopSpeaking()
        } else {
            speak(text)
        }
    }

    func speak(_ text: String) {
        stopSpeaking()
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Continue with default session if category change fails
        }

        let utterance = makeHumanUtterance(for: cleaned)
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    /// Queues a sentence/clause without interrupting current speech so FABLE speaks live as it types.
    func enqueueSpeak(_ chunk: String) {
        let cleaned = chunk.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {}
        let utterance = makeHumanUtterance(for: cleaned)
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    private func makeHumanUtterance(for text: String) -> AVSpeechUtterance {
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = 0.51
        utterance.pitchMultiplier = 1.02
        utterance.postUtteranceDelay = 0.08
        utterance.voice = Self.bestHumanVoice()
        return utterance
    }

    private static func bestHumanVoice() -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en") }
        let preferredNames = ["Zoe", "Ava", "Evan", "Nicky", "Samantha", "Daniel", "Serena"]
        if #available(iOS 16.0, *) {
            if let premium = voices.first(where: { $0.quality == .premium && preferredNames.contains(where: $0.name.contains) })
                ?? voices.first(where: { $0.quality == .premium }) {
                return premium
            }
        }
        if let enhanced = voices.first(where: { $0.quality == .enhanced && preferredNames.contains(where: $0.name.contains) })
            ?? voices.first(where: { $0.quality == .enhanced }) {
            return enhanced
        }
        return voices.first(where: { preferredNames.contains(where: $0.name.contains) })
            ?? AVSpeechSynthesisVoice(language: Locale.current.languageCode ?? "en-US")
    }

    func stopSpeaking() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            if !synthesizer.isSpeaking {
                self.isSpeaking = false
            }
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
        }
    }
}
