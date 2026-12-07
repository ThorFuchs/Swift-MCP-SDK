# Building Your First MCP Server

Prepare a bounded server catalog and let your host own identity and transport lifetime.

## Start with the public consumer

The [independent development consumer](https://github.com/ThorFuchs/Swift-MCP-SDK/blob/60c08014bbae5411046665ae59b4dda2fde20d7a/Tools/Qualification/ExternalConsumer/Sources/RC1ExternalConsumer/main.swift) constructs a server using public SDK products. Its fixture pins SDK development revision `07317eece78f15de8556014744905e3261329338`; it is not a released-version example. The separate [in-process example](https://github.com/ThorFuchs/Swift-MCP-SDK/tree/bc6c466071b39dcaac882942649c2581d29aacba/Examples/InProcessClient) corresponds to this documentation baseline.

## Assemble a catalog

1. Define a tool, resource, or prompt as a protocol-shaped JSON value. A tool needs its input schema. Attach a host callback that returns the result shape required by the operation.
2. Put registrations in `ServerCatalog`. Optional required scopes and client features constrain invocation. The host establishes the principal; client metadata is not authority.
3. Provide server implementation metadata, a cursor protector with host-managed keys and clock, and finite server policy to `Server.make`. Construction prepares and validates the catalog; it does not start a transport.
4. Install an appropriate transport and provide a host-verified principal and origin. Own the transport task and any provider work your integration starts.

For typed tools, the SDK decodes arguments after schema validation and checks structured output when an output schema applies. Omitted input and explicit JSON null are distinct. Resource-template matching is a host callback; a template definition alone does not match arbitrary URIs.

## Resource and lifecycle boundaries

Catalog preparation, request work, admission, message sizes, output, event queues, and time are bounded by their respective policies. Catalog replacement prepares a new generation; in-flight work can retain the old snapshot. Replacing a catalog does not itself publish list-change notifications.

A host must arrange cancellation and await the work it owns. Stopping core admission does not join active operations or forcibly stop a non-cooperative provider. Do not copy fixture key material or demo identity verification into a real deployment.

> Important: These APIs are a development preview. A scoped development-host consumer run does not establish a released SDK, security admission, platform coverage, or API freeze.
