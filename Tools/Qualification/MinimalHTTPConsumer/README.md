# RC1 minimal HTTP consumer (IC06 / CA05–06)

This is a distinct external Swift package, not the broad ExternalConsumer target graph. Its library imports only Foundation, MCPClient and MCPHTTPClient; the executable adds no SDK products. No server, STDIO, JSON, NIO or AsyncHTTPClient imports occur in the consumer source. A resolver may retain more root package pins than the selected build requires; absence/presence of a pin alone does not prove a linked module or mobile exclusion.

Prepare from a clean exact SDK checkout containing this template (never resolve the zero-revision template):

```sh
python3 -B Tools/Qualification/MinimalHTTPConsumer/prepare.py prepare \
  --sdk "$SDK" --sdk-revision "$(git -C "$SDK" rev-parse HEAD)" --parent "$OUTSIDE"
# For the final versioned consumer, also supply --sdk-version <approved version>.
# The actual local version tag must point to the selected commit.
```

On an approved host, in the emitted directory, explicitly resolve from the seeded lock, run `python3 -B prepare.py audit`, then build Debug and Release with automatic resolution disabled. Re-run the audit after builds. A resolver may prune root pins; every retained remote pin and actual checkout must equal the selected root lock and exact SDK identity. No drift is silently accepted. The library target `MinimalRemoteClient` is the iOS/iPadOS compile/link subject; the CLI executable is the desktop subject. Inspect actual target/link graphs, not just package resolution. A signed mobile app consuming the library must separately demonstrate actual device lifecycle and networking. Run the CLI only against an explicitly approved controlled endpoint, never automatically call discovered tools.

`MINIMAL_CONSUMER_GRAPH_MATCH_PENDING_BUILD_AND_RUNTIME` is not a native build, device or release result. Apple authentication and Foundation Models feasibility, signed host and exact versioned-consumer qualification remain independent.
