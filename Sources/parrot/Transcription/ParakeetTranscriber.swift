import FluidAudio
import Foundation

/// Parakeet TDT v3 (English) via FluidAudio's Core ML port. Models download
/// once into FluidAudio's managed cache (~600 MB) — shared with any other
/// app on the machine using the same FluidAudio version (quill included),
/// so if one's already downloaded it, this is a no-op.
actor ParakeetTranscriber: Transcriber {
    let modelID: String
    private var manager: AsrManager?

    init(model: TranscriptionModel) {
        self.modelID = model.id
    }

    func warmUp() async throws {
        guard manager == nil else { return }
        FileHandle.standardError.write(Data("loading \(modelID)...\n".utf8))
        let models = try await AsrModels.downloadAndLoad(version: .v3)
        let manager = AsrManager()
        try await manager.loadModels(models)
        self.manager = manager
        FileHandle.standardError.write(Data("✓ \(modelID) ready\n".utf8))
    }

    func transcribe(_ audio: [Float]) async throws -> String {
        if manager == nil { try await warmUp() }
        guard let manager else { throw TranscriberError.notLoaded }

        var state = try TdtDecoderState()
        let result = try await manager.transcribe(audio, decoderState: &state)
        return result.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
