// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Layer
// ───────────────────────────────────────────────────────────────
import Foundation

/// Rewrites generic transcript speaker labels into display names.
///
/// The saved transcript keeps generic labels so it stays stable when a person
/// is renamed or unassigned; readers apply their current names here instead.
public enum SpeakerNameLayer {
    /// Name for one label, or the label itself.
    public static func displayName(for label: String, names: [String: String]) -> String {
        // Reserved labels describe the recording, not a person.
        if SpeakerVoiceprintMatcher.reservedLabels.contains(label) {
            return label
        }
        guard isGenericSpeakerLabel(label) else {
            return label
        }
        guard let name = names[label] else {
            return label
        }
        let cleaned = cleanedName(name)
        // A contact saved without a name carries its address as the name, and an
        // address must never reach transcript text.
        guard !isIdentifierNotName(cleaned) else {
            return label
        }
        return cleaned.isEmpty ? label : cleaned
    }

    /// Whether a stored display name is only an identifier of a person, an address
    /// or a phone number, and so must not stand in for a name in text. A phone
    /// number holds digits and the usual separators and no letter.
    public static func isIdentifierNotName(_ name: String) -> Bool {
        if name.contains("@") {
            return true
        }
        let separators = CharacterSet(charactersIn: "+-().").union(.whitespaces)
        var hasDigit = false
        for scalar in name.unicodeScalars {
            if CharacterSet.decimalDigits.contains(scalar) {
                hasDigit = true
            } else if !separators.contains(scalar) {
                return false
            }
        }
        return hasDigit
    }

    /// Why a typed value cannot become a new person's name.
    public enum NewPersonNameProblem: Error, Equatable, Sendable {
        /// An address or a phone number: a person's display name must never be one.
        case identifier
        /// A speaker label or a reserved label: transcripts show a person's name in place of a numbered label,
        /// so a person named after one would make another speaker's lines read as theirs.
        case speakerLabel
    }

    /// The reason a typed value cannot be made into a new person, or nil when it can. Every surface that
    /// turns typed text into a person asks here, so the app and the command line refuse the same values.
    public static func newPersonNameProblem(_ text: String) -> NewPersonNameProblem? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if isIdentifierNotName(trimmed) { return .identifier }
        if isGenericSpeakerLabel(trimmed) || SpeakerVoiceprintMatcher.reservedLabels.contains(trimmed) { return .speakerLabel }
        return nil
    }

    /// The transcript with each mapped speaker-label line prefix replaced by its name.
    public static func resolve(transcript: String, names: [String: String]) -> String {
        guard !names.isEmpty else {
            return transcript
        }
        // Swift reads "\r\n" as one character, so the split works on UTF-16 to
        // keep a carriage return on its line. Empty pieces keep blank lines and
        // a trailing newline.
        return transcript
            .components(separatedBy: "\n")
            .map { resolvedLine(Substring($0), names: names) }
            .joined(separator: "\n")
    }

    private static func resolvedLine(_ line: Substring, names: [String: String]) -> String {
        let unchanged = String(line)
        var labelStart = line.startIndex
        if line.hasPrefix("[") {
            guard let closingBracket = line.firstIndex(of: "]") else {
                return unchanged
            }
            let afterBracket = line.index(after: closingBracket)
            guard afterBracket < line.endIndex, line[afterBracket] == " " else {
                return unchanged
            }
            labelStart = line.index(after: afterBracket)
        }
        guard let separator = line[labelStart...].firstIndex(of: ":") else {
            return unchanged
        }
        let label = String(line[labelStart..<separator])
        // Only the label at the start of the line is a speaker; the same words
        // later in the text belong to what was said.
        guard isGenericSpeakerLabel(label) else {
            return unchanged
        }
        let resolved = displayName(for: label, names: names)
        guard resolved != label else {
            return unchanged
        }
        return String(line[line.startIndex..<labelStart]) + resolved + String(line[separator...])
    }

    /// Whether a label is one the layer can name: a numbered speaker, never a
    /// channel, a group or an unnumbered fallback.
    public static func isGenericSpeakerLabel(_ label: String) -> Bool {
        isNumberedLabel(label, prefix: "Speaker ") || isNumberedLabel(label, prefix: "Local speaker ")
    }

    private static func isNumberedLabel(_ label: String, prefix: String) -> Bool {
        guard label.hasPrefix(prefix) else {
            return false
        }
        let suffix = label.dropFirst(prefix.count)
        guard !suffix.isEmpty else {
            return false
        }
        return suffix.allSatisfy { character in
            character.isASCII && character.isNumber
        }
    }

    /// Every label that starts a timestamped line of a transcript, in any form the transcript shows.
    public static func transcriptLabels(in transcript: String) -> Set<String> {
        Set(transcriptLabelCounts(in: transcript).keys)
    }

    /// The same labels with the number of timestamped lines each one speaks.
    public static func transcriptLabelCounts(in transcript: String) -> [String: Int] {
        var labels: [String: Int] = [:]
        // The separator is a string, as in SpeakerNameLayer.resolve: a carriage
        // return and a newline read as one character, so a character split would
        // treat a CRLF transcript as a single line.
        for rawLine in transcript.components(separatedBy: "\n") {
            var line = Substring(rawLine)
            if line.last == "\r" {
                line = line.dropLast()
            }
            guard line.first == "[" else { continue }
            guard let bracket = line.firstIndex(of: "]") else { continue }
            let afterBracket = line[line.index(after: bracket)...]
            guard afterBracket.hasPrefix(" ") else { continue }
            let spoken = afterBracket.dropFirst()
            guard let separator = spoken.range(of: ": ") else { continue }
            let label = spoken[spoken.startIndex..<separator.lowerBound]
            guard !label.isEmpty else { continue }
            labels[String(label), default: 0] += 1
        }
        return labels
    }

    private static func cleanedName(_ name: String) -> String {
        // A name must never be able to start a new transcript line.
        let singleLine = name.components(separatedBy: .newlines).joined(separator: " ")
        return singleLine.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
