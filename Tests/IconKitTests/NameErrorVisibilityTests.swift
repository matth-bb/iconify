import Testing
@testable import IconKit

@Test func newBlankDocumentShowsNoNameError() {
    #expect(!NameErrorVisibility().shows(for: IconDocument()))
}

@Test func leavingTheFieldBlankShowsTheError() {
    var v = NameErrorVisibility()
    v.fieldLostFocus()
    #expect(v.shows(for: IconDocument()))
    #expect(!v.shows(for: named("Rocket")))
}

@Test func tryingToSaveWithABadNameShowsTheError() {
    var v = NameErrorVisibility()
    v.saveAttempted()
    #expect(v.shows(for: named("a/b")))
    #expect(!v.shows(for: named("Rocket")))
}

@Test func typingAnInvalidNameWithoutLeavingTheFieldShowsNothing() {
    #expect(!NameErrorVisibility().shows(for: named("a/b")))
}
