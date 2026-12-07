# Choosing Between In-Process, STDIO and HTTP

Select an integration boundary according to process ownership, trust and deployment needs.

## In-process

`MCPInProcess` connects a client and server directly in one process. The host supplies the verified principal and owns the session; close it and await cleanup. It is not an HTTP loopback connection and does not authenticate the host's supplied identity. The [in-process consumer](https://github.com/ThorFuchs/Swift-MCP-SDK/tree/bc6c466071b39dcaac882942649c2581d29aacba/Examples/InProcessClient) demonstrates the baseline API.

## STDIO

STDIO connects separate processes through framed standard input and output. The host owns process creation, permitted descriptors, cancellation and joining. Keep protocol output separate from diagnostics. See the [standalone server example](https://github.com/ThorFuchs/Swift-MCP-SDK/tree/bc6c466071b39dcaac882942649c2581d29aacba/Examples/StdioServer). STDIO is targeted at macOS and Linux; it is not a mobile transport recommendation.

## HTTP and HTTPS

HTTP provides a network boundary and requires explicit authority, origin, identity and transport policies. The [HTTP example](https://github.com/ThorFuchs/Swift-MCP-SDK/tree/bc6c466071b39dcaac882942649c2581d29aacba/Examples/HTTPServer) uses loopback development settings; its demo verifier, credentials and certificates are not a production security policy. Use appropriate TLS, authentication and authorization established by the host, and await listener and client cleanup. Mobile server use is intended for a foreground session, not a guaranteed permanent background daemon.

The external consumer's development-host evidence covers named in-process and HTTP loopback scenarios at SDK `07317eece78f15de8556014744905e3261329338`; separate STDIO and synthetic HTTPS fixtures have their own scope. These observations do not grant full platform, security, shutdown or release admission. Consult the current product and security decisions before deploying an integration.
