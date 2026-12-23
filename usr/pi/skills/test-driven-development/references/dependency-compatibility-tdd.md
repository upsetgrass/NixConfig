# TDD pattern for dependency-compatibility bugs

Use this when the fix is primarily a dependency upgrade or packaging/config change, but the user asks for TDD or the bug is externally observable.

## Pattern

1. Write a regression test at the highest stable boundary that failed in production.
   - Prefer HTTP/API boundary tests over dependency-internal assertions.
   - For MCP protocol bugs, instantiate the real server/router and issue the same `initialize` request the failing client sends.
2. Run the test before changing the dependency and confirm RED for the expected reason.
3. Apply the minimal dependency/config/package change.
4. Re-run the targeted test and then safe broader gates.
5. If full integration tests require live browsers/network/credentials, document that and run build plus non-integration packages instead.

## Example: MCP server protocol compatibility

Regression test shape for a Go HTTP MCP server:

```go
func TestMCPServerAcceptsLatestHermesProtocolVersion(t *testing.T) {
    appServer := &AppServer{}
    appServer.mcpServer = InitMCPServer(appServer)
    router := setupRoutes(appServer)

    body := `{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"hermes-test","version":"0.0.1"}}}`
    req := httptest.NewRequest(http.MethodPost, "/mcp", strings.NewReader(body))
    req.Header.Set("Content-Type", "application/json")
    req.Header.Set("Accept", "application/json, text/event-stream")
    req.Header.Set("Mcp-Protocol-Version", "2025-11-25")

    w := httptest.NewRecorder()
    router.ServeHTTP(w, req)

    if w.Code != http.StatusOK {
        t.Fatalf("initialize with MCP protocol 2025-11-25 returned status %d, body: %s", w.Code, w.Body.String())
    }
}
```

Expected RED before SDK upgrade:

```text
400 Bad Request: Unsupported protocol version
```

Then upgrade the MCP SDK, tidy modules, and verify the test passes.
