// QuickAppTests.swift
import Testing
@testable import FocusCore

@Suite struct QuickAppTests {
    @Test func sixAppsInGridOrder() {
        #expect(QuickApp.allCases == [.phone, .messages, .whatsApp, .safari, .camera, .spotify, .notion])
    }

    @Test func onlyPublicLinks() {
        #expect(QuickApp.allCases.map { $0.urls.map(\.absoluteString) } == [
            [], ["sms:"], ["whatsapp://"], ["https://www.google.com/"], [], ["spotify://"], ["notion://"],
        ])
    }

    @Test func safariIsCalledBrowser() {
        #expect(QuickApp.safari.title == "Browser")
    }

    @Test func phoneAndCameraOpenInsideFocus() {
        #expect(QuickApp.allCases.filter(\.opensInsideFocus) == [.phone, .camera])
    }
}
