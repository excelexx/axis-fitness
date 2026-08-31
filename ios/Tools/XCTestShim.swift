// A minimal XCTest stand-in, used only by Tools/check-skin-tests.sh.
//
// XCTest ships with Xcode rather than with the Command Line Tools, so on a
// machine with only the tools the test files cannot be compiled at all — and an
// uncompilable test file is the most common way a suite silently stops covering
// anything.
//
// Everything here has the signature the real XCTest has, so a file that
// compiles against this compiles against the real one. What it does not check
// is XCTest's own behaviour, which is not the risk: the risk is a call into the
// Skin API that no longer exists, and that this catches exactly.
//
// It is never compiled into the app or into the real test target.

import Foundation

class XCTestCase {}

func XCTAssert(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try expression()
}

func XCTAssertTrue(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try expression()
}

func XCTAssertFalse(_ expression: @autoclosure () throws -> Bool, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try expression()
}

func XCTAssertEqual<T: Equatable>(_ lhs: @autoclosure () throws -> T, _ rhs: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try lhs()
    _ = try rhs()
}

func XCTAssertEqual<T: FloatingPoint>(_ lhs: @autoclosure () throws -> T, _ rhs: @autoclosure () throws -> T, accuracy: T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try lhs()
    _ = try rhs()
}

func XCTAssertNotEqual<T: Equatable>(_ lhs: @autoclosure () throws -> T, _ rhs: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try lhs()
    _ = try rhs()
}

func XCTAssertNil(_ expression: @autoclosure () throws -> Any?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try expression()
}

func XCTAssertNotNil(_ expression: @autoclosure () throws -> Any?, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try expression()
}

func XCTAssertGreaterThan<T: Comparable>(_ lhs: @autoclosure () throws -> T, _ rhs: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try lhs()
    _ = try rhs()
}

func XCTAssertGreaterThanOrEqual<T: Comparable>(_ lhs: @autoclosure () throws -> T, _ rhs: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try lhs()
    _ = try rhs()
}

func XCTAssertLessThan<T: Comparable>(_ lhs: @autoclosure () throws -> T, _ rhs: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try lhs()
    _ = try rhs()
}

func XCTAssertLessThanOrEqual<T: Comparable>(_ lhs: @autoclosure () throws -> T, _ rhs: @autoclosure () throws -> T, _ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) rethrows {
    _ = try lhs()
    _ = try rhs()
}

// Void, matching the real signature: `return XCTFail("…")` inside a Void test
// function is idiomatic and has to keep compiling.
func XCTExpectFailure(_ message: @autoclosure () -> String = "", options: Any? = nil) {}

func XCTAssertThrowsError<T>(
    _ expression: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line,
    _ errorHandler: (Error) -> Void = { _ in }
) {
    do { _ = try expression() } catch { errorHandler(error) }
}

func XCTAssertNoThrow<T>(
    _ expression: @autoclosure () throws -> T,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    _ = try? expression()
}

func XCTUnwrap<T>(
    _ expression: @autoclosure () throws -> T?,
    _ message: @autoclosure () -> String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) throws -> T {
    guard let value = try expression() else { throw XCTUnwrapFailure() }
    return value
}

struct XCTUnwrapFailure: Error {}

func XCTFail(_ message: @autoclosure () -> String = "", file: StaticString = #filePath, line: UInt = #line) {}
