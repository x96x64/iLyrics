/// The language-dependent decisions of alignment for one lyrics language.
///
/// Alignment reads these decisions from a profile instead of comparing languages. `LyricLanguage.profile` chooses the
/// profile with an exhaustive `switch`, so a new language case does not compile until every decision is made for it.
/// The field names follow `scripts/reference_validation/language_capabilities.json`, which plans further languages.
public struct LanguageProfile: Equatable, Sendable {
    /// The span of a lyric line that one fill event covers.
    public enum FillUnit: String, Sendable {
        case word, grapheme
    }

    /// How a lyric line is divided into alignment units and when its characters are checked.
    public enum Segmentation: String, Sendable {
        /// Whitespace-separated words spelled in the recognition model's alphabet. Unsupported characters are
        /// rejected before any model work.
        case whitespaceWords
        /// Characters the recognition model knows, with any other word aligned by its reading from the system
        /// tokenizer. Characters are checked while the units are formed.
        case morphologicalReadings
    }

    /// The direction in which a line is written and filled.
    public enum TextDirection: String, Sendable {
        case leftToRight, rightToLeft
    }

    /// The recognition model that aligns the language.
    public enum Recognizer: String, Sendable {
        /// The English model, prepared with the separation model on first launch.
        case english
        /// The Japanese model, downloaded and installed on first use of the language.
        case japanese
    }

    /// How forced proposals become accepted estimates.
    public enum Acceptance: String, Sendable {
        /// The acoustic acceptance rules of `VocalRules`.
        case acousticRules
        /// Every complete forced proposal is accepted, and its word timing is kept only inside the line.
        case acceptForcedProposals
    }

    /// The timing rules applied to the units of an accepted line and to its lyric checks.
    public enum GapRules: String, Sendable {
        /// Word timing is refined by `SegmentalPlacement`, and the lyric checks use the word gap thresholds.
        case wordSegments
        /// Units are repaired by `VocalRules.refineJapanese`, and the lyric checks use the Japanese gap thresholds.
        case japaneseUnits
    }

    /// How digits in a lyric line are aligned.
    public enum Numbers: String, Sendable {
        /// Supported number forms are aligned as the English words that `SpokenNumbers` gives for them.
        case englishWords
        /// A run of digits that the recognition model knows is aligned digit by digit.
        case recognizerDigits
        /// Digits are rejected, and the lyrics must spell each number as it is sung.
        case spelledOut
    }

    public let language: LyricLanguage
    public let fillUnit: FillUnit
    public let segmentation: Segmentation
    public let direction: TextDirection
    public let recognizer: Recognizer
    public let acceptance: Acceptance
    public let gapRules: GapRules
    public let numbers: Numbers
}

extension LyricLanguage {
    /// The alignment decisions for this language.
    public var profile: LanguageProfile {
        switch self {
        case .english:
            LanguageProfile(
                language: self, fillUnit: .word, segmentation: .whitespaceWords, direction: .leftToRight,
                recognizer: .english, acceptance: .acousticRules, gapRules: .wordSegments, numbers: .englishWords)
        case .japanese:
            LanguageProfile(
                language: self, fillUnit: .grapheme, segmentation: .morphologicalReadings, direction: .leftToRight,
                recognizer: .japanese, acceptance: .acceptForcedProposals, gapRules: .japaneseUnits,
                numbers: .recognizerDigits)
        case .spanish, .french, .german, .italian, .portuguese:
            // These languages have no recognition model of their own yet. Their words are folded to the English
            // model's alphabet and aligned by it, so timing can be less accurate than for English lyrics.
            LanguageProfile(
                language: self, fillUnit: .word, segmentation: .whitespaceWords, direction: .leftToRight,
                recognizer: .english, acceptance: .acousticRules, gapRules: .wordSegments, numbers: .spelledOut)
        }
    }
}
