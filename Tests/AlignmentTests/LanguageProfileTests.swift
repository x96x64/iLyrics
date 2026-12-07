import Testing

@testable import AlignmentCore

/// The language profiles must reproduce the decisions that the alignment code made by comparing languages before the
/// profiles existed, so that English and Japanese output stays the same.
struct LanguageProfileTests {
    @Test func englishKeepsTheWordPipeline() {
        let profile = LyricLanguage.english.profile
        #expect(profile.language == .english)
        #expect(profile.fillUnit == .word)
        #expect(profile.segmentation == .whitespaceWords)
        #expect(profile.direction == .leftToRight)
        #expect(profile.recognizer == .english)
        #expect(profile.acceptance == .acousticRules)
        #expect(profile.gapRules == .wordSegments)
    }

    @Test func japaneseKeepsTheReadingPipeline() {
        let profile = LyricLanguage.japanese.profile
        #expect(profile.language == .japanese)
        #expect(profile.fillUnit == .grapheme)
        #expect(profile.segmentation == .morphologicalReadings)
        #expect(profile.direction == .leftToRight)
        #expect(profile.recognizer == .japanese)
        #expect(profile.acceptance == .acceptForcedProposals)
        #expect(profile.gapRules == .japaneseUnits)
    }

    @Test func everyProfileNamesItsLanguage() {
        for language in LyricLanguage.allCases {
            #expect(language.profile.language == language)
        }
    }

    /// The alignment report records the language code only for languages aligned through readings.
    @Test func reportedLanguageCodeIsTheRawValue() {
        #expect(LyricLanguage.japanese.rawValue == "ja")
        #expect(LyricLanguage.english.rawValue == "en")
    }
}
