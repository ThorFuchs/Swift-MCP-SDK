// SPDX-License-Identifier: Apache-2.0
import Foundation
import Synchronization
import Testing
import JSON
import MCPClient
import MCPProtocol
import NIOCore
import NIOHTTP1
import NIOPosix
@testable import MCPHTTPClient

@Suite struct HTTPResponseMediaTypeCases {
    @Test func exactMediaTypesAndQuotedParameters() {
        #expect(HTTPResponseMediaType.classify(["APPLICATION/JSON ; charset=utf-8"]) == .json)
        #expect(HTTPResponseMediaType.classify(["\ttext/event-stream; charset=\"UTF-8\"\t"]) == .eventStream)
        #expect(HTTPResponseMediaType.classify(["application/json; x=\"a,b;c\\\"d\""]) == .json)
        #expect(HTTPResponseMediaType.classify(["application/json;;"]) == .json)
    }

    @Test(arguments: [
        ["application/jsonp"], ["text/event-streaming"],
        ["application/json", "text/event-stream"], ["application/json", "application/json"],
        ["application/json,text/event-stream"], ["application/json; charset=utf-8,text/event-stream"],
        ["application/json; bad"], ["application/json; charset="], ["application/json; x=\"unterminated"],
        ["application/json; x=\"a\r\nb\""], ["application /json"], ["application/json\n"], []
    ] as [[String]])
    func malformedAndAmbiguousRepresentationIsRejected(_ headers: [String]) {
        #expect(HTTPResponseMediaType.classify(headers) == nil)
    }

    // The response body is valid JSON-RPC. A lookalike or duplicated content
    // type must still not reach the consumer or retain exchange capacity.
    @Test(arguments: [
        ["application/jsonp"], ["text/event-streaming"],
        ["application/json", "text/event-stream"]
    ])
    func nativeHTTPRejectsLookalikeAndDuplicateContentTypes(_ types: [String]) async throws {
        let server = try await ServerBootstrap(group: MultiThreadedEventLoopGroup.singleton)
            .bind(host: "127.0.0.1", port: 0) { channel in
                channel.eventLoop.makeCompletedFuture {
                    try channel.pipeline.syncOperations.configureHTTPServerPipeline()
                    return try NIOAsyncChannel<HTTPServerRequestPart, HTTPServerResponsePart>(wrappingChannelSynchronously: channel)
                }
            }
        let port = try #require(server.channel.localAddress?.port)
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                try await server.executeThenClose { connections in
                    for try await connection in connections {
                        try await connection.executeThenClose { inbound, outbound in
                            for try await part in inbound {
                                guard case .end = part else { continue }
                                let payload = #"{"jsonrpc":"2.0","id":1,"result":{}}"#
                                var headers = HTTPHeaders([("Connection", "close"), ("Content-Length", "\(payload.utf8.count)")])
                                for type in types { headers.add(name: "Content-Type", value: type) }
                                try await outbound.write(.head(HTTPResponseHead(version: .http1_1, status: .ok, headers: headers)))
                                try await outbound.write(.body(.byteBuffer(ByteBuffer(string: payload))))
                                try await outbound.write(.end(nil))
                                return
                            }
                        }
                    }
                }
            }
            defer { group.cancelAll() }
            let url = try #require(URL(string: "http://127.0.0.1:\(port)/mcp"))
            let admission = ClientIOAdmission(maximumExchanges: 1, maximumBytes: 1_048_576, maximumWork: 0)
            let transport = HTTPClientTransport(endpoint: url, maximumMessageBytes: 4096,
                                                timeout: .seconds(10), admission: admission)
            let request = OutgoingRequest(id: .integer(JSONNumber(integer: 1)), method: "tools/list",
                name: nil, body: Data(#"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#.utf8))
            let calls = Mutex(0)
            do {
                try await transport.exchange(request) { _ in calls.withLock { $0 += 1 } }
                Issue.record("ambiguous response representation delivered")
            } catch HTTPClientTransportError.contentType(_) {
                #expect(calls.withLock { $0 } == 0)
            }
            #expect(admission.snapshot == .init(exchanges: 0))
        }
    }
}
