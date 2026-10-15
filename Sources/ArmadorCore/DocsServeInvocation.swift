//
//  DocsServeInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador docs-serve`: the merged archive served on `localhost:$PORT` (8000 when `PORT` is unset or
//  empty) by a small Python HTTP server, until Ctrl+C. DocC's renderer is a single-page app, so the
//  server answers `/` with a redirect to `/documentation` and every path with no file behind it with
//  the archive's `index.html`, and tells the browser to cache nothing. It logs no request.
//

/// The `docs-serve` server and its lines.
public enum DocsServeInvocation {
    /// The port served when `PORT` is unset or empty.
    public static let defaultPort = "8000"

    /// The line when there is no merged archive to serve.
    public static let missingArchiveMessage =
        "No documentation found. Run 'mise run docs' or 'mise run docs --articles-only' first."

    /// The server: `sys.argv[1]` is the directory served, `sys.argv[2]` the port.
    public static let serverProgram = """
    import sys, os
    from http.server import HTTPServer, SimpleHTTPRequestHandler

    class SPAHandler(SimpleHTTPRequestHandler):
        def do_GET(self):
            if self.path in ("/", ""):
                self.send_response(302)
                self.send_header("Location", "/documentation")
                self.end_headers()
                return
            path = self.translate_path(self.path)
            if not os.path.exists(path) or (os.path.isdir(path) and not os.path.exists(os.path.join(path, 'index.html'))):
                self.path = '/index.html'
            super().do_GET()
        def end_headers(self):
            self.send_header("Cache-Control", "no-store, must-revalidate")
            self.send_header("Pragma", "no-cache")
            self.send_header("Expires", "0")
            super().end_headers()
        def log_message(self, *args):
            pass

    os.chdir(sys.argv[1])
    server = HTTPServer(("", int(sys.argv[2])), SPAHandler)
    server.allow_reuse_address = True
    server.serve_forever()
    """

    /// The port `environment` selects.
    public static func port(environment: [String: String]) -> String {
        guard let port = environment["PORT"], !port.isEmpty else {
            return defaultPort
        }
        return port
    }

    /// The lines printed before the server starts.
    public static func startLines(port: String) -> [String] {
        ["Open: http://localhost:\(port)", "Press Ctrl+C to stop."]
    }

    /// `python3`'s arguments to serve `archive` on `port`: the server program, then its two arguments.
    public static func pythonArguments(archive: String, port: String) -> [String] {
        ["-c", serverProgram, archive, port]
    }
}
