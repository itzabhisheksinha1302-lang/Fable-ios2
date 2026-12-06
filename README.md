# FABLE — Native iOS Application (iOS 15.0+)

FABLE is an offline-first native SwiftUI application built for iOS 15.0+ (optimized for iPhone 6s) with an iOS Liquid Glass interface modeled after the hand-drawn mockups, distributed as an unsigned IPA via GitHub Actions for TrollStore.

## Architecture
- **App**: `FABLEApp`, `AppContainer` (DI), `AppRouter`
- **DesignSystem**: `FableTheme` (iOS 15-compatible Liquid Glass modifiers + Reduce Transparency fallbacks), `FableMark` (custom vector logo & real-state activity indicator)
- **Models**: `Conversation`, `ChatMessage`, `AttachmentItem`, `WorkItem`, `AppSettings`
- **Services**:
  - `AI/AIServiceProtocol.swift`, `AI/FableHTTPClient.swift` — Provider-independent HTTPS client (JSON + SSE streaming, cancellation, exponential backoff retry, context window trimming, health probe). Zero third-party vendor SDKs or embedded API keys.
  - `Persistence/ConversationStore.swift`, `SettingsStore.swift`, `KeychainStore.swift` — Atomic JSON storage with schema versioning, legacy v1 migration, and interrupted-request recovery.
  - `Attachments/ImageProcessor.swift`, `DocumentExtractor.swift`, `AttachmentManager.swift` — iPhone 6s-safe image downsampling/compression, native PDFKit/TXT/DOCX text extraction, and orphan cleanup.
  - `Network/NetworkMonitor.swift` — Apple `NWPathMonitor` reachability tracking.
  - `Export/ConversationExporter.swift` — Markdown export & native iOS sharing.
- **Views**: Splash, 2-step Onboarding, Home (`Chat | Task` + Liquid Glass composer), Chat (live lifecycle states, expandable Activity sheet, Find-in-chat, Lock chat), Sidebar drawer, Work bento grid, Settings.

## Connecting an Open-Weight AI Backend
Deploy `backend/fable_backend.py` behind HTTPS (e.g. Caddy, Nginx, Cloudflare Tunnel, Railway, or Fly.io):

```bash
export FABLE_PROVIDER=openai_compatible
export FABLE_MODEL_BASE_URL=http://127.0.0.1:11434   # e.g., Ollama, vLLM, llama.cpp
export FABLE_MODEL_NAME=llama3.1:8b
export FABLE_APP_TOKEN=your-app-shared-secret
python3 backend/fable_backend.py
```

Then configure `https://your-domain.example/v1/chat` in **Settings -> FABLE AI Endpoint** or as the GitHub Actions repository variable `FABLE_AI_ENDPOINT`.

## Running Tests
- **Backend contract tests**: `python3 -m unittest discover -s backend -p "test_*.py" -v`
- **iOS unit & integration tests**: Executed automatically in GitHub Actions (`.github/workflows/ios-release.yml`) on `macos-15` via `xcodebuild test`.
