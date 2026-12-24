import XCTest
@testable import VoiceFlyCore

final class VoiceFlySymbolInputTests: XCTestCase {
  func testUnconfirmedLettersWinOverChineseCandidates() {
    for name in ["simon", "li", "nihc", "Alice", "liMing", "test"] {
      var input = VoiceFlySymbolInput()
      XCTAssertEqual(input.begin(symbol: "@", rawInput: name, hasSelectedPrefix: false, previous: nil), name + "@")
      for key in "Mail-2.example.com" {
        XCTAssertTrue(input.passToHost(String(key), backspace: false))
      }
      XCTAssertFalse(input.passToHost(" ", backspace: false))
      XCTAssertFalse(input.passToHost("n", backspace: false))
    }
  }

  func testStandaloneMentionAndChineseAreUnchanged() {
    var input = VoiceFlySymbolInput()
    for previous: Character? in [nil, " ", "中", "，", "@"] {
      XCTAssertNil(input.begin(symbol: "@", rawInput: "", hasSelectedPrefix: false, previous: previous))
      XCTAssertFalse(input.passToHost("n", backspace: false))
    }
    XCTAssertNil(input.begin(symbol: "@", rawInput: "nihc", hasSelectedPrefix: true, previous: nil))
    XCTAssertNil(input.begin(symbol: "@", rawInput: "`abc", hasSelectedPrefix: false, previous: nil))
  }

  func testAlreadyInsertedNumericOrPastedAccount() {
    for previous: Character in ["8", "x"] {
      var input = VoiceFlySymbolInput()
      XCTAssertEqual(input.begin(symbol: "@", rawInput: "", hasSelectedPrefix: false, previous: previous), "@")
      XCTAssertTrue(input.passToHost("q", backspace: false))
    }
  }

  func testBackspaceCanCorrectDomainAndDeleteAtSign() {
    var input = VoiceFlySymbolInput()
    XCTAssertEqual(input.begin(symbol: "@", rawInput: "li", hasSelectedPrefix: false, previous: nil), "li@")
    XCTAssertTrue(input.passToHost("g", backspace: false))
    XCTAssertTrue(input.passToHost(nil, backspace: true))
    XCTAssertTrue(input.passToHost("q", backspace: false))
    XCTAssertTrue(input.passToHost(nil, backspace: true))
    XCTAssertTrue(input.passToHost(nil, backspace: true))
    XCTAssertFalse(input.passToHost("n", backspace: false))
  }

  func testSeparatorsAndNavigationEndDomainWithoutSwallowingKey() {
    for key: String? in [nil, " ", "\r", "\t", "\u{1b}", "\u{f700}", ",", ";", "!", "中", "abc"] {
      var input = VoiceFlySymbolInput()
      XCTAssertEqual(input.begin(symbol: "@", rawInput: "abc", hasSelectedPrefix: false, previous: nil), "abc@")
      XCTAssertFalse(input.passToHost(key, backspace: false))
      XCTAssertFalse(input.passToHost("a", backspace: false))
    }
  }
}

extension VoiceFlySymbolInputTests {
  func testEveryKeyboardSymbolKeepsPendingLetters() {
    var input = VoiceFlySymbolInput()
    var count = 0
    for byte in UInt8(0)...127 {
      let key = Character(UnicodeScalar(byte))
      let detected = VoiceFlySymbolInput.directSymbol(String(key))
      switch byte {
      case 33...47, 58...64, 91...96, 123...126:
        count += 1
        XCTAssertEqual(detected, key)
        XCTAssertEqual(input.begin(symbol: key, rawInput: "li", hasSelectedPrefix: false, previous: nil),
                       "li" + String(key))
        XCTAssertNil(input.begin(symbol: key, rawInput: "li", hasSelectedPrefix: true, previous: nil))
      default:
        XCTAssertNil(detected)
      }
    }
    XCTAssertEqual(count, 32)
    for key: String? in [nil, "", "ab", "。", "中", "，", "👋"] {
      XCTAssertNil(VoiceFlySymbolInput.directSymbol(key))
    }
  }

  func testURLsAndCompoundNamesStayLiteral() {
    for (prefix, symbol, tail) in [
      ("www", ".", "example.com"),
      ("https", ":", "//my-site.example.com:8080/a_b?q=A%20B&x=5#intro"),
      ("simon", ".", "li+news@example.com"),
      ("first", "_", "last@example.com"),
      ("a", "-", "b.com"),
      ("src", "/", "folder/test.swift"),
      ("C", "\\", "Users\\files"),
      ("tag", "+", "news@example.com")
    ] {
      var input = VoiceFlySymbolInput()
      XCTAssertEqual(input.begin(symbol: Character(symbol), rawInput: prefix, hasSelectedPrefix: false,
                                 previous: nil), prefix + symbol)
      for key in tail { XCTAssertTrue(input.passToHost(String(key), backspace: false), tail) }
      XCTAssertEqual(input.anchor?.symbol, Character(symbol))
      XCTAssertEqual(input.anchor?.length, tail.count)
      XCTAssertFalse(input.passToHost(" ", backspace: false))
      XCTAssertNil(input.anchor)
    }
  }

  func testNoUnexpectedEnglishAfterPunctuationOrChinese() {
    for symbol in ",;!()[]" {
      var input = VoiceFlySymbolInput()
      XCTAssertEqual(input.begin(symbol: symbol, rawInput: "abc", hasSelectedPrefix: false, previous: nil),
                     "abc" + String(symbol))
      XCTAssertFalse(input.passToHost("n", backspace: false))
    }
    for symbol in ".@-_/:" {
      var input = VoiceFlySymbolInput()
      XCTAssertNil(input.begin(symbol: symbol, rawInput: "", hasSelectedPrefix: false, previous: "你"))
      XCTAssertFalse(input.passToHost("n", backspace: false))
    }
  }

  func testEditingBackAcrossPeriodRestoresChinese() {
    var input = VoiceFlySymbolInput()
    XCTAssertEqual(input.begin(symbol: ".", rawInput: "www", hasSelectedPrefix: false, previous: nil), "www.")
    XCTAssertTrue(input.passToHost("a", backspace: false))
    XCTAssertTrue(input.passToHost(nil, backspace: true))
    XCTAssertTrue(input.passToHost(nil, backspace: true))
    XCTAssertFalse(input.passToHost("b", backspace: false))
  }
}
