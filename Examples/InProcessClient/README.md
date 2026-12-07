# In-process client and server consumer

This standalone SwiftPM executable constructs the real Core server, supplies a host-verified principal to a session, calls a tool with the real client, checks the returned text and success state, and closes the session. It uses public modules and does not use a testing transport.

From the SDK root, run:

```sh
swift run --package-path Examples/InProcessClient --disable-automatic-resolution --jobs 2 ExampleInProcessClient
```

The development consumer built, linked, and ran successfully in Debug and Release on arm64 macOS 27.3 with Swift 6.4.2 at SDK source commit `54306635aa5f3a069a5d2e897f1c4c2039cdd5e9`. Its 27-pin lock is byte-identical to the SDK root lock; the Release binary declares macOS 15 as its minimum deployment target. The iOS 18 simulator target also cross-compiled; see the [qualification receipt](../../Docs/Migration/FirstIntegration/IN-PROCESS-PRODUCT-ADMISSION.md) for its link warning and separate SDK-corrected relink. No iOS runtime was exercised. This local-path witness does not establish a versioned external consumer, minimum-runtime, platform, dependency, API-freeze, or release qualification.
