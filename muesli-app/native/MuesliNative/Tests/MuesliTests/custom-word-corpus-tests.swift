// ───────────────────────────────────────────────────────────────
// MODULE: Custom Word Corpus Tests
// ───────────────────────────────────────────────────────────────
import Testing
import Foundation
@testable import MuesliCore

private struct E {
    let word: String
    let replacement: String?
    let threshold: Double

    init(_ word: String, _ replacement: String? = nil, _ threshold: Double = 0.85) {
        self.word = word
        self.replacement = replacement
        self.threshold = threshold
    }

    var customWord: CustomWord {
        CustomWord(word: word, replacement: replacement, matchingThreshold: threshold)
    }
}

private struct CorpusRow {
    let id: String
    let cls: String
    let entries: [E]
    let text: String
    let baseline: String
    let desired: String

    init(_ id: String, _ cls: String, _ entries: [E], _ text: String, baseline: String, desired: String) {
        self.id = id
        self.cls = cls
        self.entries = entries
        self.text = text
        self.baseline = baseline
        self.desired = desired
    }
}

private let corpusClasses: [String] = [
    "exact",
    "fuzzy hit",
    "fuzzy miss",
    "ending",
    "split compound",
    "accent",
    "initial",
    "phrase punctuation",
    "hyphen name",
    "common word",
    "separator",
    "address",
    "whitespace",
    "doubled output",
    "capital",
    "delete",
    "overlap",
    "protective entry",
]

private let corpusRows: [CorpusRow] = [
    // ---- exact
    CorpusRow("exact-1", "exact", [E("Zorvanta")], "we met zorvanta today", baseline: "we met Zorvanta today", desired: "we met Zorvanta today"),
    CorpusRow("exact-2", "exact", [E("Halvern Labs")], "visit halvern labs soon", baseline: "visit Halvern Labs soon", desired: "visit Halvern Labs soon"),
    CorpusRow("exact-3", "exact", [E("museli", "muesli")], "I love museli", baseline: "I love muesli", desired: "I love muesli"),
    CorpusRow("exact-4", "exact", [E("Zorvanta")], "we met Zorvanta today", baseline: "we met Zorvanta today", desired: "we met Zorvanta today"),
    CorpusRow("exact-5", "exact", [E("Zorvanta", nil, 0.95)], "ZORVANTA shipped", baseline: "Zorvanta shipped", desired: "Zorvanta shipped"),

    // ---- fuzzy hit
    CorpusRow("fuzzy-hit-1", "fuzzy hit", [E("Zorvanta")], "we met Sorvanta today", baseline: "we met Zorvanta today", desired: "we met Zorvanta today"),
    CorpusRow("fuzzy-hit-2", "fuzzy hit", [E("Zorvanta")], "ask zorvant now", baseline: "ask Zorvanta now", desired: "ask Zorvanta now"),
    CorpusRow("fuzzy-hit-3", "fuzzy hit", [E("Halvern Labs")], "we use Halvorn Labs daily", baseline: "we use Halvern Labs daily", desired: "we use Halvern Labs daily"),
    CorpusRow("fuzzy-hit-4", "fuzzy hit", [E("kubernetes")], "deploy to kubernete today", baseline: "deploy to kubernetes today", desired: "deploy to kubernetes today"),

    // ---- fuzzy miss (text that must stay as it is)
    CorpusRow("fuzzy-miss-1", "fuzzy miss", [E("Zorvanta", nil, 0.95)], "we met Sorvanta today", baseline: "we met Sorvanta today", desired: "we met Sorvanta today"),
    CorpusRow("fuzzy-miss-2", "fuzzy miss", [E("Zorvanta")], "we met Marvelijn today", baseline: "we met Marvelijn today", desired: "we met Marvelijn today"),
    CorpusRow("fuzzy-miss-3", "fuzzy miss", [E("Zorvanta")], "we compared Zorvanta with Sorvanta", baseline: "we compared Zorvanta with Zorvanta", desired: "we compared Zorvanta with Sorvanta"),
    CorpusRow("fuzzy-miss-4", "fuzzy miss", [E("Halvern Labs")], "Halvern Studio shipped", baseline: "Halvern Studio shipped", desired: "Halvern Studio shipped"),
    CorpusRow("fuzzy-miss-5", "fuzzy miss", [E("Tolvaren", nil, 0.95)], "he told Tolvern so", baseline: "he told Tolvern so", desired: "he told Tolvern so"),

    // ---- ending
    CorpusRow("ending-compound-95", "ending", [E("Bekkerhuis", nil, 0.95)], "Bekkerhuisweg 12", baseline: "Bekkerhuis 12", desired: "Bekkerhuisweg 12"),
    CorpusRow("ending-compound-85", "ending", [E("Bekkerhuis")], "Bekkerhuisweg 12", baseline: "Bekkerhuis 12", desired: "Bekkerhuisweg 12"),
    CorpusRow("ending-possessive-95", "ending", [E("Zorvanta", nil, 0.95)], "Zorvanta's laptop", baseline: "Zorvanta laptop", desired: "Zorvanta's laptop"),
    CorpusRow("ending-plural-95", "ending", [E("Zorvanta", nil, 0.95)], "Zorvantas fiets", baseline: "Zorvanta fiets", desired: "Zorvantas fiets"),
    CorpusRow("ending-diminutive-95", "ending", [E("Bekkerhuis", nil, 0.95)], "bekkerhuisje", baseline: "Bekkerhuis", desired: "Bekkerhuisje"),
    CorpusRow("ending-typographic-apostrophe-95", "ending", [E("Zorvanta", nil, 0.95)], "Zorvanta\u{2019}s laptop", baseline: "Zorvanta laptop", desired: "Zorvanta\u{2019}s laptop"),
    CorpusRow("ending-different-word-95", "ending", [E("Bekkerhuis", nil, 0.95)], "Bekkerhuizen blijft", baseline: "Bekkerhuizen blijft", desired: "Bekkerhuizen blijft"),
    CorpusRow("ending-misheard-name-keeps-ending", "ending", [E("Zorvanta")], "Sorvanta's laptop", baseline: "Zorvanta laptop", desired: "Zorvanta's laptop"),
    CorpusRow("ending-misheard-ending-kept", "ending", [E("Zorvanta", nil, 0.95)], "Zorvantis fiets", baseline: "Zorvantis fiets", desired: "Zorvantas fiets"),
    CorpusRow("ending-misheard-ending-kept-85", "ending", [E("Zorvanta")], "Zorvantis fiets", baseline: "Zorvanta fiets", desired: "Zorvantas fiets"),
    CorpusRow("ending-longer-word-stays", "ending", [E("Bex")], "the bexton report", baseline: "the Bex report", desired: "the bexton report"),
    CorpusRow("ending-compound-laan", "ending", [E("Quistgaarde")], "Quistgaardelaan 7", baseline: "Quistgaarde 7", desired: "Quistgaardelaan 7"),

    // ---- split compound
    CorpusRow("split-compound-1", "split compound", [E("Bekkerhuisweg")], "Bekkerhuis weg 12", baseline: "Bekkerhuisweg weg 12", desired: "Bekkerhuisweg 12"),
    CorpusRow("split-compound-2", "split compound", [E("Bekker Huis")], "Bekkerhuis 12", baseline: "Bekkerhuis 12", desired: "Bekker Huis 12"),
    CorpusRow("split-compound-3", "split compound", [E("Zorvanta Labs")], "ZorvantaLabs shipped", baseline: "ZorvantaLabs shipped", desired: "Zorvanta Labs shipped"),

    // ---- accent
    CorpusRow("accent-1", "accent", [E("Öla")], "Ola zei", baseline: "Ola zei", desired: "Öla zei"),
    CorpusRow("accent-2", "accent", [E("Éverno")], "we asked everno today", baseline: "we asked everno today", desired: "we asked Éverno today"),
    CorpusRow("accent-3", "accent", [E("Öla")], "öla zei", baseline: "Öla zei", desired: "Öla zei"),
    CorpusRow("accent-4", "accent", [E("Ola"), E("Öla")], "Öla zei", baseline: "Öla zei", desired: "Öla zei"),
    CorpusRow("accent-5", "accent", [E("Öla"), E("Ola")], "ola zei", baseline: "Ola zei", desired: "Ola zei"),
    CorpusRow("accent-6", "accent", [E("Éverno", nil, 0.95)], "E\u{0301}verno came", baseline: "Éverno came", desired: "Éverno came"),

    // ---- initial
    CorpusRow("initial-1", "initial", [E("Bekkerhuis")], "Z. Bekkerhuis zei", baseline: "Z. Bekkerhuis zei", desired: "Z. Bekkerhuis zei"),
    CorpusRow("initial-2", "initial", [E("Zorvanta Bekkerhuis")], "Z. Bekkerhuis zei", baseline: "Z. Bekkerhuis zei", desired: "Z. Bekkerhuis zei"),
    CorpusRow("initial-3", "initial", [E("Zorvanta Bekkerhuis")], "Z Bekkerhuis zei", baseline: "Z Bekkerhuis zei", desired: "Z Bekkerhuis zei"),
    CorpusRow("initial-4", "initial", [E("Bekkerhuis")], "J.P. Bekkerhuis zei", baseline: "J.P. Bekkerhuis zei", desired: "J.P. Bekkerhuis zei"),

    // ---- phrase punctuation
    CorpusRow("phrase-punctuation-1", "phrase punctuation", [E("Zorvanta Halvern")], "we met zorvanta halvern, again", baseline: "we met Zorvanta Halvern, again", desired: "we met Zorvanta Halvern, again"),
    CorpusRow("phrase-punctuation-2", "phrase punctuation", [E("Zorvanta Halvern")], "Zorvanta, Halvern joined", baseline: "Zorvanta, Halvern joined", desired: "Zorvanta, Halvern joined"),
    CorpusRow("phrase-punctuation-3", "phrase punctuation", [E("Zorvanta Halvern")], "(zorvanta halvern)", baseline: "(Zorvanta Halvern)", desired: "(Zorvanta Halvern)"),
    CorpusRow("phrase-punctuation-4", "phrase punctuation", [E("Zorvanta Halvern")], "we said \"zorvanta halvern\" twice", baseline: "we said \"Zorvanta Halvern\" twice", desired: "we said \"Zorvanta Halvern\" twice"),
    CorpusRow("phrase-punctuation-5", "phrase punctuation", [E("Zorvanta Halvern")], "Zorvanta (Halvern) joined", baseline: "Zorvanta (Halvern) joined", desired: "Zorvanta (Halvern) joined"),

    // ---- hyphen name
    CorpusRow("hyphen-name-1", "hyphen name", [E("Q-Lenko")], "ask q-lenko today", baseline: "ask Q-Lenko today", desired: "ask Q-Lenko today"),
    CorpusRow("hyphen-name-2", "hyphen name", [E("Q-Lenko")], "Q Lenko zei", baseline: "Q Q-Lenko zei", desired: "Q-Lenko zei"),
    CorpusRow("hyphen-name-3", "hyphen name", [E("Q-Lenko")], "Q-Lenko's plan", baseline: "Q-Lenko plan", desired: "Q-Lenko's plan"),
    CorpusRow("hyphen-name-4", "hyphen name", [E("Q-Lenko")], "we met Q-Lenko.", baseline: "we met Q-Lenko.", desired: "we met Q-Lenko."),
    CorpusRow("hyphen-name-5", "hyphen name", [E("Q-Lenko")], "qlenko zei", baseline: "Q-Lenko zei", desired: "Q-Lenko zei"),

    // ---- common word (a plain word that must not become a name)
    CorpusRow("common-word-1", "common word", [E("Mira")], "the mire was deep", baseline: "the Mira was deep", desired: "the mire was deep"),
    CorpusRow("common-word-2", "common word", [E("Bo")], "take a bow", baseline: "take a Bo", desired: "take a bow"),
    CorpusRow("common-word-3", "common word", [E("Bekker")], "de bakker kwam", baseline: "de Bekker kwam", desired: "de bakker kwam"),
    CorpusRow("common-word-4", "common word", [E("Bex")], "the bexley report", baseline: "the Bex report", desired: "the bexley report"),
    CorpusRow("common-word-5", "common word", [E("Mira")], "Mira said hello", baseline: "Mira said hello", desired: "Mira said hello"),

    // ---- separator
    CorpusRow("separator-slash", "separator", [E("Zorvanta")], "ask Zorvanta/Halvern today", baseline: "ask Zorvanta today", desired: "ask Zorvanta/Halvern today"),
    CorpusRow("separator-slash-lowercase", "separator", [E("Zorvanta")], "ask zorvanta/halvern today", baseline: "ask Zorvanta today", desired: "ask Zorvanta/halvern today"),
    CorpusRow("separator-slash-two-entries", "separator", [E("Zorvanta"), E("Halvern")], "Zorvanta/Halvern shipped", baseline: "Zorvanta shipped", desired: "Zorvanta/Halvern shipped"),
    CorpusRow("separator-em-dash", "separator", [E("museli", "muesli")], "I love museli\u{2014}it is great", baseline: "I love muesli is great", desired: "I love muesli\u{2014}it is great"),
    CorpusRow("separator-hyphen-suffix", "separator", [E("Zorvanta")], "the Zorvanta-team shipped", baseline: "the Zorvanta shipped", desired: "the Zorvanta-team shipped"),
    CorpusRow("separator-ellipsis", "separator", [E("Zorvanta")], "ask Zorvanta\u{2026}Halvern today", baseline: "ask Zorvanta today", desired: "ask Zorvanta\u{2026}Halvern today"),
    CorpusRow("separator-typographic-quotes", "separator", [E("Zorvanta")], "\u{201C}zorvanta\u{201D} shipped", baseline: "Zorvanta shipped", desired: "\u{201C}Zorvanta\u{201D} shipped"),
    CorpusRow("separator-slash-plain-word", "separator", [E("Mira")], "ask mira/halvern today", baseline: "ask Mira today", desired: "ask Mira/halvern today"),

    // ---- address (an address or version token is left alone)
    CorpusRow("address-at-sign", "address", [E("Zorvanta")], "mail zorvanta@halvern.example now", baseline: "mail Zorvanta now", desired: "mail zorvanta@halvern.example now"),
    CorpusRow("address-digit-suffix", "address", [E("Zorvanta")], "zorvanta2 shipped", baseline: "Zorvanta shipped", desired: "zorvanta2 shipped"),
    CorpusRow("address-version", "address", [E("Zorvanta")], "use zorvanta-2.1.0 today", baseline: "use Zorvanta today", desired: "use zorvanta-2.1.0 today"),
    CorpusRow("address-domain", "address", [E("Halvern")], "see halvern.example today", baseline: "see Halvern today", desired: "see halvern.example today"),
    CorpusRow("address-mailbox", "address", [E("Halvern")], "mail halvern@halvern.example now", baseline: "mail Halvern now", desired: "mail halvern@halvern.example now"),
    CorpusRow("address-url", "address", [E("Zorvanta")], "visit www.zorvanta.example/ship now", baseline: "visit www.zorvanta.example/ship now", desired: "visit www.zorvanta.example/ship now"),

    // ---- whitespace (every character that is not part of a replaced word survives)
    CorpusRow("whitespace-line-break", "whitespace", [E("Zorvanta")], "- call Zorvanta\nwe ship friday", baseline: "- call Zorvanta ship friday", desired: "- call Zorvanta\nwe ship friday"),
    CorpusRow("whitespace-tab", "whitespace", [E("Zorvanta")], "we use zorvanta\tdaily", baseline: "we use Zorvanta", desired: "we use Zorvanta\tdaily"),
    CorpusRow("whitespace-double-space", "whitespace", [E("Zorvanta")], "a  zorvanta  b", baseline: "a  Zorvanta  b", desired: "a  Zorvanta  b"),
    CorpusRow("whitespace-break-then-near-miss", "whitespace", [E("Zorvanta")], "line one zorvanta\nSorvanta said", baseline: "line one Zorvanta said", desired: "line one Zorvanta\nZorvanta said"),
    CorpusRow("whitespace-crlf", "whitespace", [E("Zorvanta")], "we met zorvanta\r\nand left", baseline: "we met Zorvanta left", desired: "we met Zorvanta\r\nand left"),
    CorpusRow("whitespace-trailing", "whitespace", [E("Zorvanta")], "we met zorvanta \n", baseline: "we met Zorvanta \n", desired: "we met Zorvanta \n"),
    CorpusRow("whitespace-blank-line", "whitespace", [E("Zorvanta")], "we met zorvanta\n\nand left", baseline: "we met Zorvanta left", desired: "we met Zorvanta\n\nand left"),
    CorpusRow("whitespace-non-breaking-space", "whitespace", [E("Zorvanta")], "we met zorvanta\u{00A0}halvern", baseline: "we met Zorvanta", desired: "we met Zorvanta\u{00A0}halvern"),

    // ---- doubled output
    CorpusRow("doubled-output-tail", "doubled output", [E("Zorvanta", "Zorvanta Labs")], "Zorvanta Labs shipped", baseline: "Zorvanta Labs Labs shipped", desired: "Zorvanta Labs shipped"),
    CorpusRow("doubled-output-edge-period", "doubled output", [E("Halvern Inc.")], "we use Halvern Inc. today", baseline: "we use Halvern Inc.. today", desired: "we use Halvern Inc. today"),
    CorpusRow("doubled-output-phrase-tail", "doubled output", [E("Zorvanta Halvern", "Zorvanta Halvern Labs")], "the Zorvanta Halvern Labs deal", baseline: "the Zorvanta Halvern Labs Labs deal", desired: "the Zorvanta Halvern Labs deal"),
    CorpusRow("doubled-output-different-tail-stays", "doubled output", [E("Zorvanta", "Zorvanta Labs")], "zorvanta Holdings shipped", baseline: "Zorvanta Labs Holdings shipped", desired: "Zorvanta Labs Holdings shipped"),
    CorpusRow("doubled-output-edge-entry-period", "doubled output", [E("Zorvanta.")], "zorvanta. next", baseline: "Zorvanta.. next", desired: "Zorvanta. next"),
    CorpusRow("doubled-output-plain-expansion", "doubled output", [E("Zorvanta", "Zorvanta Labs")], "we met zorvanta today", baseline: "we met Zorvanta Labs today", desired: "we met Zorvanta Labs today"),
    CorpusRow("doubled-output-expanded-tail", "doubled output", [E("Quistgaarde", "Quistgaarde Groep")], "Quistgaarde Groep meldt", baseline: "Quistgaarde Groep Groep meldt", desired: "Quistgaarde Groep meldt"),

    // ---- capital
    CorpusRow("capital-sentence-start", "capital", [E("zorvanta")], "Zorvanta shipped it", baseline: "zorvanta shipped it", desired: "Zorvanta shipped it"),
    CorpusRow("capital-tussenvoegsel", "capital", [E("van der Zorvanta")], "Van der Zorvanta zei", baseline: "van der Zorvanta zei", desired: "Van der Zorvanta zei"),
    CorpusRow("capital-mid-sentence-stays-lower", "capital", [E("zorvanta")], "we met zorvanta", baseline: "we met zorvanta", desired: "we met zorvanta"),
    CorpusRow("capital-all-caps-text", "capital", [E("Zorvanta")], "ZORVANTA shipped it", baseline: "Zorvanta shipped it", desired: "Zorvanta shipped it"),
    CorpusRow("capital-lowercase-replacement-phrase", "capital", [E("zorvanta", "zorvanta labs")], "Zorvanta shipped", baseline: "zorvanta labs shipped", desired: "Zorvanta labs shipped"),

    // ---- delete (an empty replacement removes the word and one neighbouring space)
    CorpusRow("delete-middle", "delete", [E("um", "")], "we um went", baseline: "we  went", desired: "we went"),
    CorpusRow("delete-start", "delete", [E("um", "")], "um we went", baseline: " we went", desired: "we went"),
    CorpusRow("delete-end", "delete", [E("um", "")], "we went um", baseline: "we went ", desired: "we went"),
    CorpusRow("delete-before-comma", "delete", [E("um", "")], "we um, went", baseline: "we , went", desired: "we, went"),
    CorpusRow("delete-only-word", "delete", [E("um", "")], "um", baseline: "", desired: ""),
    CorpusRow("delete-twice", "delete", [E("um", "")], "we um um went", baseline: "we   went", desired: "we went"),
    CorpusRow("delete-before-period", "delete", [E("um", "")], "we went um.", baseline: "we went .", desired: "we went."),

    // ---- overlap (which entry wins when several fit)
    CorpusRow("overlap-two-word-fuzzy-vs-one-word-exact", "overlap", [E("Zorvanta"), E("Zorvanto Halvern")], "meet Zorvanta Halvorn today", baseline: "meet Zorvanto Halvern today", desired: "meet Zorvanta Halvorn today"),
    CorpusRow("overlap-longest-exact", "overlap", [E("Zorvanta"), E("Zorvanta Halvern")], "we met Zorvanta Halvern today", baseline: "we met Zorvanta Halvern today", desired: "we met Zorvanta Halvern today"),
    CorpusRow("overlap-longest-exact-reversed", "overlap", [E("Zorvanta Halvern"), E("Zorvanta")], "we met zorvanta halvern today", baseline: "we met Zorvanta Halvern today", desired: "we met Zorvanta Halvern today"),
    CorpusRow("overlap-shared-first-word", "overlap", [E("Halvern"), E("Halvern Labs")], "Halvern Labs shipped", baseline: "Halvern Labs shipped", desired: "Halvern Labs shipped"),
    CorpusRow("overlap-tie-goes-to-first", "overlap", [E("Zorvanta"), E("Zorvantu")], "we met zorvant today", baseline: "we met Zorvanta today", desired: "we met Zorvanta today"),

    // ---- protective entry (a second entry that keeps a near-miss word as it is)
    CorpusRow("protective-entry-near-miss", "protective entry", [E("Zorvanta"), E("Sorvanta")], "we compared Zorvanta with Sorvanta", baseline: "we compared Zorvanta with Sorvanta", desired: "we compared Zorvanta with Sorvanta"),
    CorpusRow("protective-entry-compound", "protective entry", [E("Bekkerhuis", nil, 0.95), E("Bekkerhuisweg", nil, 0.95)], "Bekkerhuisweg 12", baseline: "Bekkerhuisweg 12", desired: "Bekkerhuisweg 12"),
    CorpusRow("protective-entry-fixes-case", "protective entry", [E("Zorvanta"), E("Sorvanta")], "we compared zorvanta with sorvanta", baseline: "we compared Zorvanta with Sorvanta", desired: "we compared Zorvanta with Sorvanta"),
]

private let corpusRecordMode = ProcessInfo.processInfo.environment["MUESLI_CORPUS_RECORD"] == "1"

private func corpusOutput(for row: CorpusRow) -> String {
    CustomWordMatcher.apply(text: row.text, customWords: row.entries.map(\.customWord))
}

private struct ClassStats {
    var rows = 0
    var truePositives = 0
    var falsePositives = 0
    var falseNegatives = 0

    mutating func add(_ row: CorpusRow) {
        let actual = corpusOutput(for: row)
        rows += 1
        let changed = actual != row.text
        if changed && actual == row.desired {
            truePositives += 1
        }
        if changed && actual != row.desired {
            falsePositives += 1
        }
        if row.desired != row.text && actual != row.desired {
            falseNegatives += 1
        }
    }

    mutating func add(_ other: ClassStats) {
        rows += other.rows
        truePositives += other.truePositives
        falsePositives += other.falsePositives
        falseNegatives += other.falseNegatives
    }

    var precision: Double {
        let denominator = truePositives + falsePositives
        return denominator == 0 ? 1.0 : Double(truePositives) / Double(denominator)
    }

    var recall: Double {
        let denominator = truePositives + falseNegatives
        return denominator == 0 ? 1.0 : Double(truePositives) / Double(denominator)
    }

    var f1: Double {
        let p = precision
        let r = recall
        return p + r == 0 ? 0.0 : 2 * p * r / (p + r)
    }
}

private func corpusReportLine(_ name: String, _ stats: ClassStats) -> String {
    let precision = String(format: "%.2f", stats.precision)
    let recall = String(format: "%.2f", stats.recall)
    let f1 = String(format: "%.2f", stats.f1)
    return "| \(name) | \(stats.rows) | \(precision) | \(recall) | \(f1) | \(stats.falseNegatives) | \(stats.falsePositives) |"
}

private func printCorpusReport() {
    // Each row is scored against its desired output so the table shows how far
    // today's matcher is from the target: changed means the matcher altered the
    // text, a true positive agrees with desired, a false positive is a wrong
    // replacement, and a miss is a desired change the matcher did not make.
    // Precision, recall and F1 are computed from those counts (1.0 on an empty
    // denominator, F1 0.0 when both are zero), so fixes move single cells and
    // the table tracks progress row by row instead of hiding it in one total.
    print("| class | rows | precision | recall | f1 | misses | false |")
    print("|---|---|---|---|---|---|---|")

    var allStats = ClassStats()
    for cls in corpusClasses {
        var stats = ClassStats()
        for row in corpusRows where row.cls == cls {
            stats.add(row)
        }
        allStats.add(stats)
        print(corpusReportLine(cls, stats))
    }
    print(corpusReportLine("all", allStats))

    print("| row | class | text | actual | desired |")
    print("|---|---|---|---|---|")
    for row in corpusRows {
        let actual = corpusOutput(for: row)
        guard actual != row.desired else { continue }
        print("| \(row.id) | \(row.cls) | \(row.text.debugDescription) | \(actual.debugDescription) | \(row.desired.debugDescription) |")
    }
}

@Suite("Custom word corpus")
struct CustomWordCorpusTests {

    @Test("baseline column holds")
    func baselineColumnHolds() {
        if corpusRecordMode {
            for row in corpusRows {
                print("RECORD \(row.id) \(corpusOutput(for: row).debugDescription)")
            }
            return
        }

        for row in corpusRows {
            let actual = corpusOutput(for: row)
            #expect(
                actual == row.baseline,
                "row \(row.id): expected baseline \(row.baseline.debugDescription), got \(actual.debugDescription)"
            )
        }
    }

    @Test("corpus shape")
    func corpusShape() {
        #expect(corpusClasses.count == 18)
        #expect(Set(corpusClasses).count == corpusClasses.count)

        let ids = corpusRows.map(\.id)
        #expect(Set(ids).count == ids.count, "corpus row ids are not unique")

        let knownClasses = Set(corpusClasses)
        for row in corpusRows {
            #expect(knownClasses.contains(row.cls), "row \(row.id) names unknown class \(row.cls.debugDescription)")
        }

        for cls in corpusClasses {
            let count = corpusRows.filter { $0.cls == cls }.count
            #expect(count >= 3, "class \(cls) has only \(count) rows")
        }
    }

    @Test("per class report")
    func perClassReport() {
        printCorpusReport()
    }
}
