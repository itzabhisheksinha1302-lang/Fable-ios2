import Foundation
import Speech
import AVFoundation
import Combine

@MainActor
final class VoiceInputService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var isRecording: Bool = false
    @Published private(set) var isSpeaking: Bool = false
    @Published var isListeningForWakeWord: Bool = false
    @Published var errorMessage: String?

    private let audioEngine = AVAudioEngine()
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale.current)
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var silenceTimer: Timer?
    private var lastCapturedText: String = ""

    private let synthesizer = AVSpeechSynthesizer()
    private var audioPlayer: AVAudioPlayer?
    private struct NeuralQueueItem {
        let text: String
        let voiceProfile: MascotVoiceProfile?
    }
    private var neuralTTSQueue: [NeuralQueueItem] = []
    private var isPlayingNeuralQueue = false
    var neuralAPIKey: String? = nil

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Voice Dictation (SFSpeechRecognizer)

    func toggleRecording(
        onTranscription: @escaping (String) -> Void,
        onAutoFinish: ((String) -> Void)? = nil
    ) {
        if isRecording {
            stopRecording()
        } else {
            startRecording(onTranscription: onTranscription, onAutoFinish: onAutoFinish)
        }
    }

    func startRecording(
        onTranscription: @escaping (String) -> Void,
        onAutoFinish: ((String) -> Void)? = nil
    ) {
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
                        self.beginAudioCapture(onTranscription: onTranscription, onAutoFinish: onAutoFinish)
                    }
                }
            }
        }
    }


    /// Listens in-app for "Hey Fable" (iOS 15 foreground) and triggers `onWake` when detected.
    func startWakeWordListening(onWake: @escaping () -> Void) {
        guard !isRecording, !isSpeaking else { return }
        SFSpeechRecognizer.requestAuthorization { [weak self] auth in
            Task { @MainActor in
                guard let self, auth == .authorized else { return }
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    Task { @MainActor in
                        guard granted else { return }
                        self.isListeningForWakeWord = true
                        self.beginAudioCapture(onTranscription: { transcript in
                            let lower = transcript.lowercased()
                            if lower.contains("hey fable") || lower.contains("hey, fable") || lower.contains("a fable") {
                                self.isListeningForWakeWord = false
                                self.stopRecording()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                    onWake()
                                }
                            }
                        }, onAutoFinish: nil)
                    }
                }
            }
        }
    }

    func stopWakeWordListening() {
        isListeningForWakeWord = false
        stopRecording()
    }

    func stopRecording() {
        silenceTimer?.invalidate()
        silenceTimer = nil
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

    private func beginAudioCapture(
        onTranscription: @escaping (String) -> Void,
        onAutoFinish: ((String) -> Void)? = nil
    ) {
        stopRecording()
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            errorMessage = "Speech recognizer is not available right now."
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
            audioEngine.reset()

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            guard recordingFormat.sampleRate > 0, recordingFormat.channelCount > 0 else {
                errorMessage = "Microphone audio format unavailable. Please try again."
                return
            }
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
                        let text = result.bestTranscription.formattedString
                        self.lastCapturedText = text
                        onTranscription(text)
                        if let onAutoFinish, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            self.silenceTimer?.invalidate()
                            self.silenceTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { _ in
                                Task { @MainActor in
                                    let finalSpoken = self.lastCapturedText.trimmingCharacters(in: .whitespacesAndNewlines)
                                    self.stopRecording()
                                    if !finalSpoken.isEmpty {
                                        onAutoFinish(finalSpoken)
                                    }
                                }
                            }
                        }
                    }
                    if error != nil || (result?.isFinal ?? false) {
                        let finalSpoken = self.lastCapturedText.trimmingCharacters(in: .whitespacesAndNewlines)
                        self.stopRecording()
                        if let onAutoFinish, !finalSpoken.isEmpty {
                            onAutoFinish(finalSpoken)
                        }
                    }
                }
            }
        } catch {
            stopRecording()
            errorMessage = "Could not start microphone: \(error.localizedDescription)"
        }
    }

    // MARK: - Read Aloud (AVSpeechSynthesizer)


    /// Speaks text using Gemini's studio-human neural TTS (`gemini-2.5-flash-preview-tts`, voice: Kore)
    /// when a Gemini API key is configured, falling back to AVSpeechSynthesizer if offline or unavailable.
    func speakHuman(_ text: String, geminiAPIKey: String?, voiceProfile: MascotVoiceProfile? = nil) {
        let cleaned = cleanForSpeech(text)
        guard !cleaned.isEmpty else { return }
        if let key = geminiAPIKey?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty {
            self.neuralAPIKey = key
            neuralTTSQueue.append(NeuralQueueItem(text: cleaned, voiceProfile: voiceProfile))
            processNeuralQueueIfNeeded()
        } else {
            enqueueSpeak(cleaned, voiceProfile: voiceProfile)
        }
    }

    private func cleanForSpeech(_ text: String) -> String {
        text
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "__", with: "")
            .replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "#", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func processNeuralQueueIfNeeded() {
        guard !isPlayingNeuralQueue, !neuralTTSQueue.isEmpty else { return }
        guard let key = neuralAPIKey, !key.isEmpty else {
            let next = neuralTTSQueue.removeFirst()
            enqueueSpeak(next.text, voiceProfile: next.voiceProfile)
            return
        }
        isPlayingNeuralQueue = true
        let nextItem = neuralTTSQueue.removeFirst()
        let nextText = nextItem.text
        let profile = nextItem.voiceProfile
        isSpeaking = true

        Task {
            do {
                let audioData: Data
                if !key.hasPrefix("AIza") {
                    let voiceId = profile?.elevenLabsVoiceId ?? "21m00Tcm4TlvDq8ikWAM"
                    audioData = try await fetchElevenLabsMP3(text: nextText, apiKey: key, voiceId: voiceId)
                } else {
                    let voiceName = profile?.geminiVoiceName ?? "Kore"
                    audioData = try await fetchGeminiNeuralWAV(text: nextText, apiKey: key, voiceName: voiceName)
                }
                await MainActor.run {
                    do {
                        try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .duckOthers])
                        try AVAudioSession.sharedInstance().setActive(true)
                        let player = try AVAudioPlayer(data: audioData)
                        if profile != nil {
                            player.enableRate = true
                            player.rate = 1.05
                        }
                        self.audioPlayer = player
                        player.prepareToPlay()
                        player.play()
                        let playbackRate = Double(player.rate > 0 ? player.rate : 1.0)
                        let duration = max(0.3, player.duration / playbackRate)
                        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.05) {
                            self.isPlayingNeuralQueue = false
                            if self.neuralTTSQueue.isEmpty {
                                self.isSpeaking = false
                            } else {
                                self.processNeuralQueueIfNeeded()
                            }
                        }
                    } catch {
                        self.isPlayingNeuralQueue = false
                        self.enqueueSpeak(nextText, voiceProfile: profile)
                    }
                }
            } catch {
                await MainActor.run {
                    self.isPlayingNeuralQueue = false
                    self.enqueueSpeak(nextText, voiceProfile: profile)
                }
            }
        }
    }


    private func fetchElevenLabsMP3(text: String, apiKey: String, voiceId: String = "21m00Tcm4TlvDq8ikWAM") async throws -> Data {
        guard let url = URL(string: "https://api.elevenlabs.io/v1/text-to-speech/\(voiceId)") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("audio/mpeg", forHTTPHeaderField: "Accept")
        req.setValue(apiKey, forHTTPHeaderField: "xi-api-key")
        let body: [String: Any] = [
            "text": text,
            "model_id": "eleven_turbo_v2_5",
            "voice_settings": [
                "stability": 0.45,
                "similarity_boost": 0.78
            ]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode), !data.isEmpty else {
            throw URLError(.badServerResponse)
        }
        return data
    }

    private func fetchGeminiNeuralWAV(text: String, apiKey: String, voiceName: String = "Kore") async throws -> Data {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-preview-tts:generateContent?key=\(apiKey)") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "contents": [["parts": [["text": text]]]],
            "generationConfig": [
                "responseModalities": ["AUDIO"],
                "speechConfig": [
                    "voiceConfig": [
                        "prebuiltVoiceConfig": ["voiceName": voiceName]
                    ]
                ]
            ]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let cands = root["candidates"] as? [[String: Any]],
              let content = cands.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let inline = (parts.first?["inlineData"] as? [String: Any]) ?? (parts.first?["inline_data"] as? [String: Any]),
              let b64 = inline["data"] as? String,
              let rawAudio = Data(base64Encoded: b64) else {
            throw URLError(.cannotDecodeContentData)
        }
        // If already RIFF WAV, return directly; otherwise wrap 24kHz 16-bit mono PCM in WAV header
        if rawAudio.prefix(4) == Data("RIFF".utf8) {
            return rawAudio
        }
        return Self.wrapPCM24kHzMonoInWAV(rawAudio)
    }

    private static func wrapPCM24kHzMonoInWAV(_ pcm: Data) -> Data {
        let sampleRate: UInt32 = 24000
        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate: UInt32 = sampleRate * UInt32(channels) * UInt32(bitsPerSample / 8)
        let blockAlign: UInt16 = channels * (bitsPerSample / 8)
        let dataSize = UInt32(pcm.count)
        let chunkSize = 36 + dataSize

        var header = Data()
        header.append(contentsOf: "RIFF".utf8)
        header.append(contentsOf: withUnsafeBytes(of: chunkSize.littleEndian) { Array($0) })
        header.append(contentsOf: "WAVE".utf8)
        header.append(contentsOf: "fmt ".utf8)
        header.append(contentsOf: withUnsafeBytes(of: UInt32(16).littleEndian) { Array($0) })
        header.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian) { Array($0) })
        header.append(contentsOf: withUnsafeBytes(of: channels.littleEndian) { Array($0) })
        header.append(contentsOf: withUnsafeBytes(of: sampleRate.littleEndian) { Array($0) })
        header.append(contentsOf: withUnsafeBytes(of: byteRate.littleEndian) { Array($0) })
        header.append(contentsOf: withUnsafeBytes(of: blockAlign.littleEndian) { Array($0) })
        header.append(contentsOf: withUnsafeBytes(of: bitsPerSample.littleEndian) { Array($0) })
        header.append(contentsOf: "data".utf8)
        header.append(contentsOf: withUnsafeBytes(of: dataSize.littleEndian) { Array($0) })
        header.append(pcm)
        return header
    }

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
            try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .duckOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Continue with default session if category change fails
        }

        let utterance = makeHumanUtterance(for: cleaned)
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    /// Queues a sentence/clause without interrupting current speech so FABLE speaks live as it types.
    func enqueueSpeak(_ chunk: String, voiceProfile: MascotVoiceProfile? = nil) {
        let cleaned = chunk.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .duckOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {}
        let utterance = makeHumanUtterance(for: cleaned, voiceProfile: voiceProfile)
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    private func makeHumanUtterance(for text: String, voiceProfile: MascotVoiceProfile? = nil) -> AVSpeechUtterance {
        let clean = text
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "__", with: "")
            .replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "#", with: "")
        let utterance = AVSpeechUtterance(string: clean)
        utterance.rate = voiceProfile?.speechRate ?? 0.49
        utterance.pitchMultiplier = voiceProfile?.pitchMultiplier ?? 1.04
        utterance.preUtteranceDelay = 0.02
        utterance.postUtteranceDelay = 0.06
        utterance.voice = Self.bestHumanVoice(preferredName: voiceProfile?.preferredSystemVoice)
        return utterance
    }

    private static func bestHumanVoice(preferredName: String? = nil) -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("en") }
        if let preferredName,
           let exact = voices.first(where: { $0.name.localizedCaseInsensitiveContains(preferredName) }) {
            return exact
        }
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
        neuralTTSQueue.removeAll()
        isPlayingNeuralQueue = false
        audioPlayer?.stop()
        audioPlayer = nil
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
