import Foundation
import Observation
import os

/// Which free on-device model fits this phone. 8 GB phones get Qwen3 4B. Smaller phones get 1.7B so the app is not jetsam'd.
enum OpenModelFit {
    static let largeMemoryBytes: UInt64 = 7_500_000_000

    static func prefersLarge(bytes: UInt64) -> Bool {
        bytes >= largeMemoryBytes
    }

    static var prefersLargeOnThisPhone: Bool {
        prefersLarge(bytes: ProcessInfo.processInfo.physicalMemory)
    }

    static var displayName: String {
        prefersLargeOnThisPhone ? "Qwen3 4B" : "Qwen3 1.7B"
    }

    static var downloadSize: String {
        prefersLargeOnThisPhone ? "2.3 GB" : "1 GB"
    }
}

/// Readable from the model task. `OpenModelStatus.ready` is main-actor only.
enum OpenModelReady {
    private static let flag = OSAllocatedUnfairLock(initialState: false)

    static var value: Bool { flag.withLock { $0 } }

    static func set(_ ready: Bool) {
        flag.withLock { $0 = ready }
    }
}

@MainActor
@Observable
final class OpenModelStatus {
    static let shared = OpenModelStatus()

    var ready = false
    var downloading = false
    var failed = false
    var fraction = 0.0
    var failure: String?

    var detail: String? {
        if ready { return nil }
        if failed {
            if let failure, !failure.isEmpty { return failure }
            return L10n.text("The free on-device model didn't download. Open Bro to try again.")
        }
        if downloading {
            let percent = Int((min(1, max(0, fraction)) * 100).rounded())
            return L10n.text("Downloading \(OpenModelFit.displayName)… \(percent)%")
        }
        return L10n.text("Bro uses \(OpenModelFit.displayName) on this iPhone. The first download is \(OpenModelFit.downloadSize), then it stays on the phone.")
    }
}

#if canImport(MLXFoundationModels)
import FoundationModels
import HuggingFace
import MLXFoundationModels
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import Tokenizers

@available(iOS 27, *)
final class OpenWeightBrain: @unchecked Sendable {
    static let shared = OpenWeightBrain()

    private let lock = NSLock()
    private var model: MLXLanguageModel?
    private var running: Task<Void, Never>?

    func languageModel() -> MLXLanguageModel {
        lock.lock()
        defer { lock.unlock() }
        if let model { return model }
        let created = Self.make()
        model = created
        return created
    }

    func prepare() async {
        let model = languageModel()
        if await model.isAvailable {
            await MainActor.run {
                OpenModelStatus.shared.ready = true
                OpenModelStatus.shared.downloading = false
                OpenModelStatus.shared.failed = false
                OpenModelStatus.shared.failure = nil
                OpenModelReady.set(true)
            }
            NSLog("GYMBRO_MODEL weights on disk")
        }
        if await MainActor.run(body: { OpenModelStatus.shared.ready }) {
            LanguageModelSession(model: model, instructions: GymBroPrompts.coach).prewarm()
            return
        }
        let task = lock.withLock { () -> Task<Void, Never> in
            if let existing = running { return existing }
            let created = Task { await self.load(model) }
            running = created
            return created
        }
        await task.value
        if await MainActor.run(body: { !OpenModelStatus.shared.ready }) {
            lock.withLock { running = nil }
        }
    }

    private func load(_ model: MLXLanguageModel) async {
        await MainActor.run {
            OpenModelStatus.shared.downloading = true
            OpenModelStatus.shared.failed = false
        }
        do {
            try await model.preload()
            await MainActor.run {
                OpenModelStatus.shared.ready = true
                OpenModelStatus.shared.downloading = false
                OpenModelStatus.shared.failed = false
                OpenModelStatus.shared.failure = nil
                OpenModelStatus.shared.fraction = 1
                OpenModelReady.set(true)
            }
            LanguageModelSession(model: model, instructions: GymBroPrompts.coach).prewarm()
        } catch {
            let message = String(describing: error)
            NSLog("GYMBRO_MODEL load failed: %@", message)
            await MainActor.run {
                OpenModelStatus.shared.ready = false
                OpenModelStatus.shared.downloading = false
                OpenModelStatus.shared.failed = true
                OpenModelStatus.shared.failure = message
                OpenModelReady.set(false)
            }
        }
    }

    private static func make() -> MLXLanguageModel {
        let configuration = OpenModelFit.prefersLargeOnThisPhone
            ? LLMRegistry.qwen3_4b_4bit
            : LLMRegistry.qwen3_1_7b_4bit
        return #huggingFaceLanguageModel(
            configuration: configuration,
            capabilities: [.guidedGeneration, .toolCalling],
            progress: LoadProgressHandlers(
                download: { progress in
                    let fraction = progress.fractionCompleted
                    Task { @MainActor in
                        OpenModelStatus.shared.fraction = fraction
                        OpenModelStatus.shared.downloading = true
                    }
                },
                weights: { progress in
                    let fraction = progress.fractionCompleted
                    Task { @MainActor in
                        OpenModelStatus.shared.fraction = max(OpenModelStatus.shared.fraction, fraction)
                    }
                }
            )
        )
    }
}

#endif
