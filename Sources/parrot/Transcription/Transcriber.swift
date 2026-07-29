import Foundation

protocol Transcriber {
    var modelID: String { get }
    /// Loads the model into memory, downloading first if not already cached.
    /// Call once at startup so the first hotkey press isn't blocked on it.
    func warmUp() async throws
    func transcribe(_ audio: [Float]) async throws -> String
}
