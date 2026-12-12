@main struct Harness {
    static func main() {
        var n = 0
        for _ in 0..<32 {
            var l = TaskRetentionLedger<[UInt8]>(maximumEntries: 3, maximumBytes: 100)
            let a = Array("é".utf8), b = Array("e\u{301}".utf8)
            precondition(a != b); n += 1
            precondition(l.admit([(a, 30),(b, 40)])); n += 1
            precondition(l.count == 2 && l.retainedBytes == 70 && l.contains(a) && l.contains(b)); n += 1
            precondition(!l.admit([([1], 30),([2], 0)])); n += 1
            precondition(l.count == 2 && l.retainedBytes == 70 && !l.contains([1])); n += 1
            precondition(!l.admit([(a, 80)])); n += 1
            precondition(l.admit([(a, 20),([1], 40)])); n += 1
            precondition(l.count == 3 && l.retainedBytes == 100); n += 1
            precondition(!l.admit([([2], 0)])); n += 1
            precondition(l.admit([([1], 0)])); n += 1
            precondition(l.count == 3 && l.retainedBytes == 60); n += 1
            precondition(l.admit([(b, 41),(b, 40)])); n += 1
            precondition(l.retainedBytes == 60); n += 1
            precondition(!l.admit([(b, UInt64.max)])); n += 1
            precondition(l.retainedBytes == 60); n += 1
        }
        print("TASK_RETENTION_CONTROLS=\(n) PASS")
    }
}
