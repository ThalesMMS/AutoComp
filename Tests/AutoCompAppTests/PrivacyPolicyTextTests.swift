@testable import AutoCompApp
import Foundation
import XCTest

final class PrivacyPolicyTextTests: XCTestCase {
    func testPrivacySettingsExposeSourcePolicyDomainRulesAndDeleteAll() throws {
        let settingsSource = try settingsSourceContents(packageRoot: packageRoot())

        XCTAssertTrue(settingsSource.contains("Section(\"Source policy\")"))
        XCTAssertTrue(settingsSource.contains("AX text"))
        XCTAssertTrue(settingsSource.contains("Clipboard"))
        XCTAssertTrue(settingsSource.contains("Screen OCR"))
        XCTAssertTrue(settingsSource.contains("Debug logs"))
        XCTAssertTrue(settingsSource.contains("Section(\"Local metrics\")"))
        XCTAssertTrue(settingsSource.contains("Keep local productivity counters"))
        XCTAssertTrue(settingsSource.contains("Reset Productivity Metrics"))
        XCTAssertTrue(settingsSource.contains("Counters and latency reports are stored locally as numbers only"))
        XCTAssertTrue(settingsSource.contains("Remote backend"))
        XCTAssertTrue(settingsSource.contains("Domain collection rules"))
        XCTAssertTrue(settingsSource.contains("DomainNormalization.canonicalDomainStringAllowingEmpty(from: draftPrivacyDomain)"))
        XCTAssertTrue(settingsSource.contains("Delete All Local Privacy Data"))
        XCTAssertTrue(settingsSource.contains("remoteBackendExposure(sourceEnabled: settings.clipboardContextEnabled)"))
        XCTAssertTrue(settingsSource.contains("remoteBackendExposure(sourceEnabled: settings.screenContextEnabled)"))
        XCTAssertTrue(settingsSource.contains("Add language hint"))
        XCTAssertTrue(settingsSource.contains("Clear language hints"))
        XCTAssertTrue(settingsSource.contains("WritingPreferences.suggestedLanguageHints"))
        XCTAssertTrue(settingsSource.contains("Preference prompt block"))
        XCTAssertTrue(settingsSource.contains("Prompt examples"))
        XCTAssertTrue(settingsSource.contains("personalizationPromptSampleLimit"))
    }
}
