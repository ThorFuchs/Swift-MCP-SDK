# In-process client and server consumer

This standalone SwiftPM executable constructs the real Core server, supplies a host-verified principal to a session, calls a tool with the real client, and closes the session. It uses public modules and does not use a testing transport.

**Pending product admission:** the integrated SDK intentionally does not yet declare the `MCPInProcess` library product. After the required narrow maintainer admission, run `swift run --package-path Examples/InProcessClient ExampleInProcessClient` from the SDK root. This prepared consumer has not yet been built or run and does not establish runtime or release qualification.
