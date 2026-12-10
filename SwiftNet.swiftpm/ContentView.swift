import SwiftUI
import UIKit
import ObjectiveC

// MARK: - Objective-C Runtime Helfer für tvOS UIWebView

@objc private protocol TVUIWebViewMethods {
    func loadRequest(_ request: URLRequest)
    func goBack()
    func goForward()
    func reload()
    var canGoBack: Bool { get }
    var canGoForward: Bool { get }
    var scalesPageToFit: Bool { get set }
    var scrollView: UIScrollView { get }
    func stringByEvaluatingJavaScript(from script: String) -> String?
}

// MARK: - Interaktiver WebView-Container für Apple TV Remote
final class TVBrowserContainerView: UIView {
    var webView: UIView?
    let cursorView = UIView()
    var cursorPosition: CGPoint = CGPoint(x: 400, y: 300)
    var isCursorMode: Bool = false {
        didSet {
            cursorView.isHidden = !isCursorMode
            if isCursorMode {
                DispatchQueue.main.async {
                    self.window?.rootViewController?.setNeedsFocusUpdate()
                    self.window?.rootViewController?.updateFocusIfNeeded()
                }
            }
        }
    }
    var onExitCursorMode: (() -> Void)?
    private var lastTouchPoint: CGPoint?

    override var canBecomeFocused: Bool {
        return isCursorMode
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupWebView()
        setupCursor()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupWebView()
        setupCursor()
    }

    private func setupWebView() {
        if let webViewClass = NSClassFromString("UIWebView") as? UIView.Type {
            let view = webViewClass.init(frame: bounds)
            view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.isUserInteractionEnabled = false
            let proxy = unsafeBitCast(view, to: TVUIWebViewMethods.self)
            proxy.scalesPageToFit = true
            addSubview(view)
            self.webView = view
        }
    }

    private func setupCursor() {
        cursorView.frame = CGRect(x: 0, y: 0, width: 32, height: 32)
        cursorView.layer.cornerRadius = 16
        cursorView.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.85)
        cursorView.layer.borderColor = UIColor.white.cgColor
        cursorView.layer.borderWidth = 3
        cursorView.layer.shadowColor = UIColor.black.cgColor
        cursorView.layer.shadowOpacity = 0.6
        cursorView.layer.shadowRadius = 5
        cursorView.isHidden = true
        addSubview(cursorView)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if cursorPosition == CGPoint(x: 400, y: 300), bounds.width > 0 {
            cursorPosition = CGPoint(x: bounds.midX, y: bounds.midY)
        }
        cursorView.center = cursorPosition
    }

    // 1. Touch-Fläche der Siri Remote (Wischen)
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isCursorMode, let touch = touches.first else {
            super.touchesBegan(touches, with: event)
            return
        }
        lastTouchPoint = touch.location(in: self)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard isCursorMode, let touch = touches.first else {
            super.touchesMoved(touches, with: event)
            return
        }
        let current = touch.location(in: self)
        if let last = lastTouchPoint {
            let dx = (current.x - last.x) * 0.45
            let dy = (current.y - last.y) * 0.45
            moveCursor(dx: dx, dy: dy)
        }
        lastTouchPoint = current
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        lastTouchPoint = nil
        super.touchesEnded(touches, with: event)
    }

    // 2. Physische Tasten (Steuerkreuz-Ring, Klick & Menü-Taste)
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        guard isCursorMode else {
            super.pressesBegan(presses, with: event)
            return
        }
        let step: CGFloat = 15
        for press in presses {
            switch press.type {
            case .upArrow:
                moveCursor(dx: 0, dy: -step)
            case .downArrow:
                moveCursor(dx: 0, dy: step)
            case .leftArrow:
                moveCursor(dx: -step, dy: 0)
            case .rightArrow:
                moveCursor(dx: step, dy: 0)
            case .select:
                clickAtCursor()
            case .menu:
                isCursorMode = false
                onExitCursorMode?()
            default:
                super.pressesBegan(presses, with: event)
            }
        }
    }

    private func moveCursor(dx: CGFloat, dy: CGFloat) {
        guard let webView = webView else { return }
        let proxy = unsafeBitCast(webView, to: TVUIWebViewMethods.self)
        let scroll = proxy.scrollView

        var newX = cursorPosition.x + dx
        var newY = cursorPosition.y + dy

        let margin: CGFloat = 60
        if newY > bounds.height - margin {
            let maxOffset = max(0, scroll.contentSize.height - scroll.bounds.height)
            let targetY = min(maxOffset, scroll.contentOffset.y + (newY - (bounds.height - margin)))
            scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: targetY), animated: false)
            newY = bounds.height - margin
        } else if newY < margin {
            let targetY = max(0, scroll.contentOffset.y - (margin - newY))
            scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: targetY), animated: false)
            newY = margin
        }

        newX = max(16, min(bounds.width - 16, newX))
        newY = max(16, min(bounds.height - 16, newY))
        cursorPosition = CGPoint(x: newX, y: newY)
        cursorView.center = cursorPosition
    }

    private func clickAtCursor() {
        guard let webView = webView else { return }

        UIView.animate(withDuration: 0.1, animations: {
            self.cursorView.transform = CGAffineTransform(scaleX: 0.7, y: 0.7)
        }) { _ in
            UIView.animate(withDuration: 0.1) {
                self.cursorView.transform = .identity
            }
        }

        let x = Int(cursorPosition.x)
        let y = Int(cursorPosition.y)
        let js = """
        (function() {
            var el = document.elementFromPoint(\(x), \(y));
            if (el) {
                el.focus();
                el.click();
                var link = el.closest('a');
                if (link && link.href) { window.location.href = link.href; }
            }
        })();
        """

        let selector = NSSelectorFromString("stringByEvaluatingJavaScriptFromString:")
        if webView.responds(to: selector) {
            _ = webView.perform(selector, with: js)
        }
    }
}

// MARK: - Representable

struct WebView: UIViewRepresentable {
    @Binding var urlToLoad: String
    @Binding var shouldLoad: Bool
    @Binding var action: String?
    @Binding var isCursorMode: Bool

    func makeUIView(context: Context) -> TVBrowserContainerView {
        let container = TVBrowserContainerView()
        container.onExitCursorMode = {
            DispatchQueue.main.async {
                isCursorMode = false
            }
        }
        if let webView = container.webView, let url = formattedURL(from: urlToLoad) {
            let proxy = unsafeBitCast(webView, to: TVUIWebViewMethods.self)
            proxy.loadRequest(URLRequest(url: url))
        }
        return container
    }

    func updateUIView(_ uiView: TVBrowserContainerView, context: Context) {
        if uiView.isCursorMode != isCursorMode {
            uiView.isCursorMode = isCursorMode
        }

        guard let webView = uiView.webView else { return }
        let proxy = unsafeBitCast(webView, to: TVUIWebViewMethods.self)

        if shouldLoad {
            if let url = formattedURL(from: urlToLoad) {
                proxy.loadRequest(URLRequest(url: url))
            }
            DispatchQueue.main.async {
                shouldLoad = false
            }
        }

        if let currentAction = action {
            switch currentAction {
            case "back":
                if proxy.canGoBack { proxy.goBack() }
            case "forward":
                if proxy.canGoForward { proxy.goForward() }
            case "reload":
                proxy.reload()
            default:
                break
            }
            DispatchQueue.main.async {
                action = nil
            }
        }
    }

    private func formattedURL(from string: String) -> URL? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return URL(string: trimmed)
        }
        return URL(string: "https://" + trimmed)
    }
}

// MARK: - Browser UI

struct ContentView: View {

    // Tabs
    @State private var tabs: [String] = ["https://example.com"]
    @State private var selectedTab = 0

    // Loading & Cursor
    @State private var shouldLoad = false
    @State private var action: String? = nil
    @State private var progress: CGFloat = 0.0
    @State private var showProgress = false
    @State private var isCursorMode = false

    var body: some View {
        VStack(spacing: 0) {

            // TABS
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(tabs.indices, id: \.self) { i in
                        HStack(spacing: 6) {
                            Button(shorten(tabs[i])) {
                                selectedTab = i
                                shouldLoad = true
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(i == selectedTab ? Color.blue.opacity(0.3) : Color.clear)
                            .cornerRadius(8)

                            Button("✕") {
                                closeTab(i)
                            }
                            .font(.system(size: 18))
                            .padding(.trailing, 4)
                        }
                    }

                    Button("+") {
                        tabs.append("https://example.com")
                        selectedTab = tabs.count - 1
                        shouldLoad = true
                    }
                    .font(.system(size: 26))
                }
                .padding(.horizontal)
            }
            .padding(.vertical, 8)
            .background(Color.gray.opacity(0.25))
            .disabled(isCursorMode)

            // URL BAR + ICON BUTTONS
            HStack(spacing: 12) {

                TextField("URL eingeben", text: Binding(
                    get: { tabs[selectedTab] },
                    set: {
                        tabs[selectedTab] = $0
                        shouldLoad = false
                    }
                ))
                .textFieldStyle(.plain)

                Button("←") { action = "back" }
                    .font(.system(size: 26))
                    .padding(.horizontal, 6)

                Button("→") { action = "forward" }
                    .font(.system(size: 26))
                    .padding(.horizontal, 6)

                Button("↻") { action = "reload" }
                    .font(.system(size: 32))
                    .padding(.horizontal, 6)

                Button("⏵") {
                    showProgress = true
                    progress = 0.0
                    animateProgress()
                    shouldLoad = true
                }
                .font(.system(size: 32))
                .padding(.horizontal, 6)

                // Cursor-Modus für die Webseite
                Button(isCursorMode ? "Cursor aktiv" : "🖱️ Seite") {
                    isCursorMode.toggle()
                }
                .font(.system(size: 24))
                .padding(.horizontal, 10)
                .background(isCursorMode ? Color.blue.opacity(0.4) : Color.clear)
                .cornerRadius(8)
            }
            .padding()
            .background(Color.gray.opacity(0.15))
            .disabled(isCursorMode)

            // Fortschrittsleiste
            if showProgress {
                Rectangle()
                    .fill(Color.blue)
                    .frame(height: 4)
                    .scaleEffect(x: progress, y: 1, anchor: .leading)
                    .animation(.linear(duration: 0.3), value: progress)
            }

            // WebView mit Cursor
            WebView(
                urlToLoad: Binding(
                    get: { tabs[selectedTab] },
                    set: { tabs[selectedTab] = $0 }
                ),
                shouldLoad: $shouldLoad,
                action: $action,
                isCursorMode: $isCursorMode
            )
            .edgesIgnoringSafeArea(.bottom)
        }
    }

    // MARK: - Helpers

    func shorten(_ url: String) -> String {
        let maxLen = 15
        return url.count > maxLen ? String(url.prefix(maxLen)) + "…" : url
    }

    func closeTab(_ index: Int) {
        tabs.remove(at: index)
        if tabs.isEmpty {
            tabs.append("https://example.com")
        }
        selectedTab = min(selectedTab, tabs.count - 1)
        shouldLoad = true
    }

    func animateProgress() {
        progress = 0.2
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { progress = 0.5 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { progress = 0.8 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            progress = 1.0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                showProgress = false
            }
        }
    }
}
