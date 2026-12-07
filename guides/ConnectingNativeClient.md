# Connecting a Native Swift MCP Client

Use a client transport supplied and owned by your application.

## Construct and discover

The [independent public-API consumer](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/60c08014bbae5411046665ae59b4dda2fde20d7a/Tools/Qualification/ExternalConsumer/Sources/RC1ExternalConsumer/main.swift) creates a `Client` over an in-process session and over an HTTP loopback transport. It exercises discovery, tools, resources, prompts and joined cleanup against SDK development revision `07317eece78f15de8556014744905e3261329338`. It is a qualification fixture, not a released-version installation recipe.

Create `Client` with a `ClientTransport` and, when needed, `ClientConfiguration`. Configuration declares host callbacks and capabilities for roots, sampling and elicitation. The client does not start or own the transport or create a persistent protocol session. Call `discover()` to inspect server capabilities and check the supported protocol revision.

## Use the catalog

List tools, resources or prompts and pass each opaque `nextCursor` back unchanged until no cursor remains. Separate pages do not promise a server snapshot. Tool listing also records observed schema and, for transports that mirror tool parameters in headers, rejects invalid header annotations. Calls use observed tool metadata where available; successful structured tool results are checked when the client has an applicable output schema and validation is enabled.

`callTool` supports progress and log callbacks, and configured handlers answer supported multi-round inputs. `readResource` returns text or decoded binary contents. `getPrompt` accepts string-valued named arguments. Standard responses are checked against the frozen schema; extension-specific results require the appropriate extension consumer's validation.

## Own the exchange

Requests run on the caller's tasks. Cancelling a task cancels its exchange according to the transport contract. A transport awaits each receive callback to provide backpressure; the application must close and join the session, subprocess, listener or client resources it owns. Server failures, invalid responses and transport failures remain distinct error paths.

This is development documentation. Platform, security, API-freeze and release admission are separate from a successful example on one host.
