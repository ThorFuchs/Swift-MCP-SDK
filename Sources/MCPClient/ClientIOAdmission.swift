// SPDX-License-Identifier: Apache-2.0
import Synchronization

/// One owner's finite admission envelope, not a heap/RSS measurement.
/// All three dimensions are reserved atomically and released by the same
/// structured scope. No queue, waiting task, retry, or global account.
package final class ClientIOAdmission: Sendable {
    package struct Charge: Sendable, Equatable {
        package let exchanges: Int
        package let bytes: UInt64
        package let work: UInt64

        package init(exchanges: Int, bytes: UInt64 = 0, work: UInt64 = 0) {
            self.exchanges = exchanges; self.bytes = bytes; self.work = work
        }

        // Reserve one configured wire-operation envelope across the whole
        // logical call. This is capacity, not an observed parse/encode cost.
        package static func wire(input: UInt64, output: UInt64, retained: UInt64, work: UInt64) -> Self? {
            guard let bytes = checkedSum([input, output, retained]) else { return nil }
            return .init(exchanges: 1, bytes: bytes, work: work)
        }

        // Count request Data and its transport byte-buffer representation.
        // Reserve response capacity for the SSE partial line, accumulated
        // event and delivery payload; JSON collection and the bounded auth
        // challenge drain fit within the same sequential response allowance.
        package static func http(body: UInt64, responseLimit: Int) -> Self? {
            guard responseLimit > 0 else { return nil }
            let request = body.multipliedReportingOverflow(by: 2)
            let response = UInt64(responseLimit).multipliedReportingOverflow(by: 3)
            guard !request.overflow, !response.overflow,
                  let bytes = checkedSum([request.partialValue, max(65_536, response.partialValue)]) else { return nil }
            return .init(exchanges: 1, bytes: bytes)
        }

        // Charge every admitted HTTP header representation, even replacement.
        package static func header(nameBytes: UInt64, valueBytes: UInt64) -> Self? {
            guard let bytes = checkedSum([32, nameBytes, valueBytes]) else { return nil }
            return .init(exchanges: 0, bytes: bytes)
        }

        private static func checkedSum(_ values: [UInt64]) -> UInt64? {
            var total: UInt64 = 0
            for value in values {
                let next = total.addingReportingOverflow(value)
                guard !next.overflow else { return nil }
                total = next.partialValue
            }
            return total
        }
    }

    private struct Usage {
        var exchanges = 0
        var bytes: UInt64 = 0
        var work: UInt64 = 0
    }

    private let capacity: Charge
    private let usage = Mutex(Usage())

    package init(maximumExchanges: Int, maximumBytes: UInt64, maximumWork: UInt64) {
        precondition(maximumExchanges > 0 && maximumBytes > 0)
        capacity = .init(exchanges: maximumExchanges, bytes: maximumBytes, work: maximumWork)
    }

    // One offline-profile wire envelope, or eight balanced envelopes, fit.
    // Count also bounds calls using smaller/custom (including zero) quotas.
    package static func coreDefault() -> ClientIOAdmission {
        .init(maximumExchanges: 64, maximumBytes: 1_073_741_824, maximumWork: 512_000_000)
    }

    // One transport instance and all its value copies share this account.
    package static func httpDefault() -> ClientIOAdmission {
        .init(maximumExchanges: 64, maximumBytes: 536_870_912, maximumWork: 0)
    }

    package var snapshot: Charge {
        usage.withLock { .init(exchanges: $0.exchanges, bytes: $0.bytes, work: $0.work) }
    }

    package func reserve(_ charge: Charge) -> Bool {
        usage.withLock {
            guard charge.exchanges >= 0,
                  charge.exchanges <= capacity.exchanges - $0.exchanges,
                  charge.bytes <= capacity.bytes - $0.bytes,
                  charge.work <= capacity.work - $0.work else { return false }
            $0.exchanges += charge.exchanges
            $0.bytes += charge.bytes
            $0.work += charge.work
            return true
        }
    }

    package func release(_ charge: Charge) {
        usage.withLock {
            precondition(charge.exchanges >= 0 && charge.exchanges <= $0.exchanges
                         && charge.bytes <= $0.bytes && charge.work <= $0.work)
            $0.exchanges -= charge.exchanges
            $0.bytes -= charge.bytes
            $0.work -= charge.work
        }
    }
}
