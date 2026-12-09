// ───────────────────────────────────────────────────────────────
// MODULE: People View Model
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Foundation
import MuesliCore
import Observation

// MARK: - 2. PEOPLE VALUES

struct PersonWithVoice: Sendable, Equatable, Identifiable {
    let personID: String
    let displayName: String
    let sampleCount: Int
    let lastHeardAt: Date

    var id: String { personID }
}

/// One stored voice sample as plain values, so no vector and no print leaves the read task.
struct PersonVoiceSample: Sendable, Equatable, Identifiable {
    let id: Int64
    let meetingID: Int64
    let meetingTitle: String
    let speakerLabel: String
    let speechSeconds: Double
    let sampleStart: Double?
    let sampleEnd: Double?
    let recordingPath: String?
    let createdAt: Date

    var recordingURL: URL? {
        guard let recordingPath, !recordingPath.isEmpty else { return nil }
        return URL(fileURLWithPath: recordingPath)
    }
}

struct UnnamedVoiceRow: Sendable, Equatable, Identifiable {
    let id: Int64
    let meetingID: Int64
    let meetingTitle: String
    let speakerLabel: String
    let createdAt: Date
}

struct VoiceCalibrationSummary: Sendable, Equatable {
    let sampleCount: Int
    let meetingCount: Int
    let rows: [SpeakerThresholdCalibration.Row]
}

struct PeopleSpeakerSwitch: Sendable, Equatable, Identifiable {
    let id: String
    let label: String
    let description: String
}

// MARK: - 3. PEOPLE VIEW MODEL

@MainActor
@Observable
final class PeopleViewModel {
    // The People page header and the Settings page render the same setting definitions by
    // these ids, so both write the same config fields.
    nonisolated static let switches: [PeopleSpeakerSwitch] = [
        PeopleSpeakerSwitch(id: "speaker_voice_memory", label: "Remember voices",
            description: "Keeps one voice sample per speaker on this Mac to recognize people later."),
        PeopleSpeakerSwitch(id: "speaker_auto_naming", label: "Name speakers automatically",
            description: "Applies a name only when a voice clearly matches a known person."),
        PeopleSpeakerSwitch(id: "speaker_live_names", label: "Show live speaker names",
            description: "Shows a provisional name while the meeting runs.")
    ]
    /// The line under an empty calibration card. A failed read must not claim the samples are too few.
    nonisolated static func emptyCalibrationNote(failed: Bool) -> String {
        failed
            ? "Calibration could not be computed."
            : "Calibration needs confirmed voice samples from at least two meetings."
    }
    nonisolated static let calibrationSteps: [Float] = [0.40, 0.45, 0.50, 0.55, 0.60, 0.65, 0.70, 0.75]
    nonisolated static let unnamedVoiceLimit = 20

    let databaseURL: URL
    private let config: @MainActor () -> AppConfig

    private(set) var people: [PersonWithVoice] = []
    private(set) var unnamedVoices: [UnnamedVoiceRow] = []
    private(set) var unnamedTruncated = false
    private(set) var selectedPersonID: String?
    private(set) var samples: [PersonVoiceSample] = []
    private(set) var calibration: VoiceCalibrationSummary?
    private(set) var calibrationFailed = false
    private(set) var hasLoaded = false
    private(set) var loadFailed = false
    private(set) var hasLoadedSamples = false
    private(set) var samplesFailed = false
    private(set) var errorMessage: String?

    // Only the newest calibration run may assign its summary, so a slow earlier run cannot
    // overwrite a fresher one and a forgotten voice is never described after it is gone.
    private var calibrationRun = 0

    init(databaseURL: URL, config: @escaping @MainActor () -> AppConfig = { AppConfig() }) {
        self.databaseURL = databaseURL
        self.config = config
    }

    convenience init(controller: MuesliController) {
        self.init(
            databaseURL: controller.speakerIdentityStore.resolvedDatabaseURL,
            config: { controller.config }
        )
    }

    var selectedPerson: PersonWithVoice? {
        people.first { $0.personID == selectedPersonID }
    }

    /// Re-reads the people and the voices nobody has named yet. A failed read keeps what is shown.
    func reload() async {
        let url = databaseURL
        // One row beyond the shown limit proves more voices follow, so the note appears only
        // when rows are actually held back.
        let fetchLimit = Self.unnamedVoiceLimit + 1
        // A voice print carries an embedding vector, so every read stays inside the detached
        // task: only these plain rows cross back, and no vector is kept on the model.
        do {
            let loaded = try await Task.detached(priority: .userInitiated) {
                () -> ([PersonWithVoice], [UnnamedVoiceRow]) in
                let store = DictationStore(databaseURL: url)
                let people = try store.peopleWithVoices().map { person in
                    PersonWithVoice(
                        personID: person.personID,
                        displayName: person.displayName,
                        sampleCount: person.sampleCount,
                        lastHeardAt: person.lastHeardAt
                    )
                }
                var meetings: [Int64: (title: String, recordingPath: String?)] = [:]
                func meetingEntry(_ meetingID: Int64) -> (title: String, recordingPath: String?) {
                    if let cached = meetings[meetingID] { return cached }
                    let record = try? store.meeting(id: meetingID)
                    let trimmed = record?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let entry = (
                        title: trimmed.isEmpty ? "Untitled meeting" : trimmed,
                        recordingPath: record?.savedRecordingPath
                    )
                    meetings[meetingID] = entry
                    return entry
                }
                let unnamed = try store.unnamedVoiceprints()
                    .filter { $0.id != nil }
                    .prefix(fetchLimit)
                    .compactMap { voiceprint -> UnnamedVoiceRow? in
                        guard let id = voiceprint.id else { return nil }
                        let entry = meetingEntry(voiceprint.meetingID)
                        return UnnamedVoiceRow(
                            id: id,
                            meetingID: voiceprint.meetingID,
                            meetingTitle: entry.title,
                            speakerLabel: voiceprint.speakerLabel,
                            createdAt: voiceprint.createdAt
                        )
                    }
                return (people, unnamed)
            }.value
            people = loaded.0
            unnamedVoices = Array(loaded.1.prefix(Self.unnamedVoiceLimit))
            unnamedTruncated = loaded.1.count > Self.unnamedVoiceLimit
            errorMessage = nil
            hasLoaded = true
            loadFailed = false
            if let selectedPersonID, !people.contains(where: { $0.personID == selectedPersonID }) {
                self.selectedPersonID = nil
                samples = []
                hasLoadedSamples = false
                samplesFailed = false
            }
        } catch {
            loadFailed = true
            errorMessage = "Voices could not be loaded."
        }
    }

    /// Picks the person whose samples the page shows. A nil choice clears the detail list.
    func select(personID: String?) async {
        selectedPersonID = personID
        samples = []
        hasLoadedSamples = false
        samplesFailed = false
        errorMessage = nil
        guard let personID else { return }
        await loadSamples(personID: personID)
    }

    private func loadSamples(personID: String) async {
        let url = databaseURL
        errorMessage = nil
        do {
            let loaded = try await Task.detached(priority: .userInitiated) { () -> [PersonVoiceSample] in
                let store = DictationStore(databaseURL: url)
                let rows = try store.voiceSamples(personID: personID).filter { $0.id != nil }
                var meetings: [Int64: (title: String, recordingPath: String?)] = [:]
                func meetingEntry(_ meetingID: Int64) -> (title: String, recordingPath: String?) {
                    if let cached = meetings[meetingID] { return cached }
                    let record = try? store.meeting(id: meetingID)
                    let trimmed = record?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let entry = (
                        title: trimmed.isEmpty ? "Untitled meeting" : trimmed,
                        recordingPath: record?.savedRecordingPath
                    )
                    meetings[meetingID] = entry
                    return entry
                }
                return rows.compactMap { voiceprint -> PersonVoiceSample? in
                    guard let id = voiceprint.id else { return nil }
                    let entry = meetingEntry(voiceprint.meetingID)
                    return PersonVoiceSample(
                        id: id,
                        meetingID: voiceprint.meetingID,
                        meetingTitle: entry.title,
                        speakerLabel: voiceprint.speakerLabel,
                        speechSeconds: voiceprint.speechSeconds,
                        sampleStart: voiceprint.sampleStart,
                        sampleEnd: voiceprint.sampleEnd,
                        recordingPath: entry.recordingPath,
                        createdAt: voiceprint.createdAt
                    )
                }
            }.value
            // A person picked while this read ran owns the list now, so the late answer is dropped.
            guard selectedPersonID == personID else { return }
            samples = loaded
            hasLoadedSamples = true
            samplesFailed = false
        } catch {
            // A failure belongs to the person that was read, so a later choice keeps its own state.
            guard selectedPersonID == personID else { return }
            samplesFailed = true
            errorMessage = "Voice samples could not be loaded."
        }
    }

    func deleteSample(id: Int64) async {
        let url = databaseURL
        let config = self.config()
        let personID = selectedPersonID
        // A successful reload clears the message, so a failure is reported after it.
        var failure: String?
        do {
            try await Task.detached(priority: .userInitiated) {
                guard let personID else {
                    // A sample list belongs to one selected person, so this is a fallback.
                    try DictationStore(databaseURL: url).deleteVoiceSample(id: id)
                    return
                }
                try SpeakerAssignmentService(
                    store: DictationStore(databaseURL: url),
                    config: { config }
                ).removeVoiceSample(id: id, personID: personID)
            }.value
        } catch {
            failure = "That sample could not be deleted."
        }
        // The sample is gone from the store, so a follow-up read that fails must not show it again.
        if failure == nil {
            samples.removeAll { $0.id == id }
        }
        await reload()
        if let selectedPersonID {
            await loadSamples(personID: selectedPersonID)
        }
        if let failure {
            errorMessage = failure
        }
    }

    /// Forgets every stored sample of one person. The detail page stays open when the write fails.
    @discardableResult
    func forgetVoices(personID: String) async -> Bool {
        let url = databaseURL
        let config = self.config()
        var failure: String?
        do {
            try await Task.detached(priority: .userInitiated) {
                try SpeakerAssignmentService(
                    store: DictationStore(databaseURL: url),
                    config: { config }
                ).forgetVoices(personID: personID)
            }.value
        } catch {
            failure = "That voice could not be forgotten."
        }
        if failure == nil, selectedPersonID == personID {
            selectedPersonID = nil
            samples = []
            hasLoadedSamples = false
            samplesFailed = false
        }
        await reload()
        if let failure {
            // Nothing was removed, so the summary still describes the stored samples.
            errorMessage = failure
            return false
        }
        calibration = nil
        calibrationFailed = false
        calibrationRun += 1
        return true
    }

    func forgetAllVoices() async {
        let url = databaseURL
        var failure: String?
        do {
            try await Task.detached(priority: .userInitiated) {
                try DictationStore(databaseURL: url).forgetAllVoices()
            }.value
        } catch {
            failure = "Voices could not be forgotten."
        }
        // A failed write removed nothing, so the selection, the samples and the summary still describe stored voices.
        if failure == nil {
            selectedPersonID = nil
            samples = []
            hasLoadedSamples = false
            samplesFailed = false
            calibration = nil
            calibrationFailed = false
            calibrationRun += 1
        }
        await reload()
        if let failure {
            errorMessage = failure
        }
    }

    /// Replays the naming thresholds over every confirmed sample and keeps only the summary.
    func loadCalibration(margin: Double) async {
        calibrationRun += 1
        let run = calibrationRun
        let url = databaseURL
        let steps = Self.calibrationSteps
        let stepMargin = Float(margin)
        // The replay must use the speech floors the live matcher uses, or a rate would describe
        // a threshold that no meeting is ever named by.
        let config = self.config()
        do {
            let summary = try await Task.detached(priority: .userInitiated) { () -> VoiceCalibrationSummary in
                let store = DictationStore(databaseURL: url)
                var samples: [SpeakerThresholdCalibration.Sample] = []
                for person in try store.peopleWithVoices() {
                    for sample in try store.voiceSamples(personID: person.personID) {
                        samples.append(
                            SpeakerThresholdCalibration.Sample(
                                meetingID: sample.meetingID,
                                personID: person.personID,
                                embedding: sample.embedding,
                                modelKey: sample.modelKey,
                                speechSeconds: sample.speechSeconds
                            )
                        )
                    }
                }
                let rows = SpeakerThresholdCalibration.leaveOneMeetingOut(
                    samples: samples,
                    steps: steps,
                    margin: stepMargin,
                    minimumSuggestSeconds: config.speakerMinimumSuggestSeconds,
                    minimumTeachSeconds: config.speakerMinimumTeachSeconds
                )
                return VoiceCalibrationSummary(
                    sampleCount: samples.count,
                    meetingCount: Set(samples.map(\.meetingID)).count,
                    rows: rows
                )
            }.value
            guard run == calibrationRun else { return }
            calibration = summary
            calibrationFailed = false
        } catch {
            guard run == calibrationRun else { return }
            calibration = nil
            calibrationFailed = true
            errorMessage = "Calibration could not be computed."
        }
    }
}
