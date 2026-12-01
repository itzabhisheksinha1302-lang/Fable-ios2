# FABLE for iOS

Native SwiftUI application targeting iOS 15 and iPhone 6s.

## Current foundation
- SwiftUI interface with SF system typography and translucent material styling.
- Monochrome surfaces with restrained blue interaction glow and selected colourful SF Symbols.
- Local chat history saved on-device and restored after relaunch.
- Recent conversation context is sent with requests to FABLE's configured HTTPS inference endpoint.
- The interface and saved conversation history remain available offline; AI generation requires internet access and a configured inference service.
- GitHub Actions builds an unsigned IPA and publishes it as a GitHub Release asset.

## Important limitations
- No Gemini SDK, Gemini endpoint, or embedded model-provider API key is used.
- A hosted FABLE inference endpoint has not yet been configured in this repository. Until one is deployed and supplied through the app build configuration, AI replies will report that the service is not configured.
- Image understanding, document text extraction, plugin integrations, and export workflows are not implemented yet.
- The IPA is not App Store signed. A successful CI build does not replace testing on a physical iPhone.

The app's package size should grow from real bundled resources and capabilities, not arbitrary padding. A 100 MB minimum is not a technical requirement for a native SwiftUI app.
