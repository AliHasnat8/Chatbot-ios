// Turns an HTML file into a paginated A4 PDF with WebKit (no extra tools needed).
// Usage: swift Tools/html-to-pdf.swift input.html output.pdf
import AppKit
import WebKit

let args = CommandLine.arguments
guard args.count == 3, let html = try? String(contentsOfFile: args[1], encoding: .utf8) else {
    print("usage: html-to-pdf input.html output.pdf"); exit(1)
}
let output = URL(fileURLWithPath: args[2]).absoluteURL

final class Printer: NSObject, WKNavigationDelegate {
    let web = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 1100))
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 1100), styleMask: [.borderless], backing: .buffered, defer: false)

    func start(_ html: String) {
        window.contentView = web
        web.navigationDelegate = self
        web.loadHTMLString(html, baseURL: nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let info = NSPrintInfo()
        info.paperSize = NSSize(width: 595, height: 842)
        info.topMargin = 36; info.bottomMargin = 36; info.leftMargin = 36; info.rightMargin = 36
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.jobDisposition = .save
        info.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = output
        let operation = webView.printOperation(with: info)
        operation.showsPrintPanel = false
        operation.showsProgressPanel = false
        operation.view?.frame = NSRect(x: 0, y: 0, width: 800, height: 1100)
        operation.runModal(for: window, delegate: self, didRun: #selector(done), contextInfo: nil)
    }

    @objc func done() {
        print("pdf written: \(output.path)")
        exit(0)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let printer = Printer()
printer.start(html)
DispatchQueue.main.asyncAfter(deadline: .now() + 30) { print("timed out"); exit(2) }
app.run()
