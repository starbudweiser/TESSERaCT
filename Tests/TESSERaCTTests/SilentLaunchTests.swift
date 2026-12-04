import Testing
@testable import TESSERaCT

@MainActor
@Suite struct SilentLaunchTests {
    @Test func isAskedForByTheArgumentOrByStartingHidden() {
        #expect(!SilentLaunch.isRequested(arguments: ["TESSERaCT"], isHidden: false))
        #expect(SilentLaunch.isRequested(arguments: ["TESSERaCT", "--silent"], isHidden: false))
        #expect(SilentLaunch.isRequested(arguments: ["TESSERaCT"], isHidden: true))
    }
}
