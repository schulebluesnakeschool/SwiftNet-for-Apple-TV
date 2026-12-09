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
}

// MARK: - Representable

struct WebView: UIViewRepresentable {
    @Binding var urlToLoad: String
    @Binding var shouldLoad: Bool
    @Binding var action: String?
    
    func makeUIView(context: Context) -> UIView {
        if let webViewClass = NSClassFromString("UIWebView") as? UIView.Type {
            let webView = webViewClass.init()
            let proxy = unsafeBitCast(webView, to: TVUIWebViewMethods.self)
            proxy.scalesPageToFit = true
            
            if let url = formattedURL(from: urlToLoad) {
                proxy.loadRequest(URLRequest(url: url))
            }
            return webView
        }
        
        let fallback = UILabel()
        fallback.text = "UIWebView auf dieser tvOS-Version nicht verfügbar"
        fallback.textAlignment = .center
        return fallback
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        guard NSClassFromString("UIWebView") != nil,
              uiView.responds(to: #selector(TVUIWebViewMethods.loadRequest(_:))) else {
            return
        }
        
        let proxy = unsafeBitCast(uiView, to: TVUIWebViewMethods.self)
        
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
    
    // Loading
    @State private var shouldLoad = false
    @State private var action: String? = nil
    @State private var progress: CGFloat = 0.0
    @State private var showProgress = false
    
    var body: some View {
        VStack(spacing: 0) {
            
            // TABS
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(tabs.indices, id: \.self) { i in
                        HStack(spacing: 6) {
                            
                            // Tab title (max 15 chars)
                            Button(shorten(tabs[i])) {
                                selectedTab = i
                                shouldLoad = true
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(i == selectedTab ? Color.blue.opacity(0.3) : Color.clear)
                            .cornerRadius(8)
                            
                            // Close tab
                            Button("✕") {
                                closeTab(i)
                            }
                            .font(.system(size: 18))
                            .padding(.trailing, 4)
                        }
                    }
                    
                    // Neuer Tab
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
                
                // Safari-Style Load Icon
                Button("⏵") {
                    showProgress = true
                    progress = 0.0
                    animateProgress()
                    shouldLoad = true
                }
                .font(.system(size: 32))
                .padding(.horizontal, 6)
            }
            .padding()
            .background(Color.gray.opacity(0.15))
            
            // Fortschrittsleiste
            if showProgress {
                Rectangle()
                    .fill(Color.blue)
                    .frame(height: 4)
                    .scaleEffect(x: progress, y: 1, anchor: .leading)
                    .animation(.linear(duration: 0.3), value: progress)
            }
            
            // WebView
            WebView(
                urlToLoad: Binding(
                    get: { tabs[selectedTab] },
                    set: { tabs[selectedTab] = $0 }
                ),
                shouldLoad: $shouldLoad,
                action: $action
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
