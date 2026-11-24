import Foundation

var testFailures = 0
var testGroups = 0

func expect(_ cond: @autoclosure () -> Bool, _ msg: String, file: String = #file, line: Int = #line) {
    if !cond() {
        testFailures += 1
        print("✗ \((file as NSString).lastPathComponent):\(line) \(msg)")
    }
}

func expectNear(_ a: Double, _ b: Double, tol: Double, _ msg: String, file: String = #file, line: Int = #line) {
    expect(abs(a - b) <= tol, "\(msg) (got \(a), want \(b) ± \(tol))", file: file, line: line)
}

func group(_ name: String, _ body: () -> Void) {
    testGroups += 1
    body()
}

final class MemoryStore: KeyValueStore {
    private var dict: [String: Any] = [:]
    func object(forKey defaultName: String) -> Any? { dict[defaultName] }
    func set(_ value: Any?, forKey defaultName: String) { dict[defaultName] = value }
    func removeObject(forKey defaultName: String) { dict[defaultName] = nil }
}
