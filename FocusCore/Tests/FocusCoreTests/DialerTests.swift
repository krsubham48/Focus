import Testing
@testable import FocusCore

@Suite struct DialerTests {
    @Test func formattedNumbersBecomeTelLinks() {
        #expect(Dialer.url(for: "+91 98765-43210")?.absoluteString == "tel:+919876543210")
        #expect(Dialer.url(for: "(080) 2345 6789")?.absoluteString == "tel:08023456789")
        #expect(Dialer.url(for: "*121#")?.absoluteString == "tel:*121%23")
    }

    @Test func nothingToDialGivesNoLink() {
        #expect(Dialer.url(for: "") == nil)
        #expect(Dialer.url(for: "+ -") == nil)
    }
}
