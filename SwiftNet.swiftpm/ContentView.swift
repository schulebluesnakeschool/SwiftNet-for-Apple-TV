import SwiftUI
import UIKit

// MARK: - WebView Wrapper

class WebViewWrapper: UIWebView {
    
    func loadURL(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        self.loadRequest(URLRequest(url: url))
    }
    
    func goBackPage() {
        if self.canGoBack { self.goBack() }
    }
    
    func goForwardPage() {
        if self.canGoForward { self.goForward() }
    }
    
    func reloadPage() {
        self.reload()
    }
}

// MARK: - Representable

struct WebView: UIViewRepresentable {
    @Binding var urlToLoad: String
    @Binding var shouldLoad: Bool
    @Binding var action: String?
    
    func makeUIView(context: Context) -> WebViewWrapper {
        let view = WebViewWrapper()
        view.scalesPageToFit = true
        return view
    }
    
    func updateUIView(_ uiView: WebViewWrapper, context: Context) {
        
        if shouldLoad {
            uiView.loadURL(urlToLoad)
            shouldLoad = false
        }
        
        if let action = action {
            switch action {
            case "back": uiView.goBackPage()
            case "forward": uiView.goForwardPage()
            case "reload": uiView.reloadPage()
            default: break
            }
        }
        
        action = nil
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
                HStack(spacing: 8) {
                    ForEach(tabs.indices, id: \.self) { i in
                        HStack(spacing: 4) {
                            
                            // Tab title (max 15 chars)
                            Button(shorten(tabs[i])) {
                                selectedTab = i
                                shouldLoad = true
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(i == selectedTab ? Color.blue.opacity(0.2) : Color.clear)
                            .cornerRadius(8)
                            
                            // Close tab
                            Button("✕") {
                                closeTab(i)
                            }
                            .font(.system(size: 16))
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
            .padding(.vertical, 6)
            .background(Color(UIColor.systemGray5))
            
            // URL BAR + ICON BUTTONS
            HStack {
                
                TextField("URL eingeben", text: Binding(
                    get: { tabs[selectedTab] },
                    set: {
                        tabs[selectedTab] = $0
                        shouldLoad = false
                    }
                ))
                .textFieldStyle(RoundedBorderTextFieldStyle())
                
                Button("←") { action = "back" }
                    .font(.system(size: 26))
                    .padding(.horizontal, 6)
                
                Button("→") { action = "forward" }
                    .font(.system(size: 26))
                    .padding(.horizontal, 6)
                
                Button("↻") { action = "reload" }
                    .font(.system(size: 32))
                    .padding(.horizontal, 6)
                
                // Safari‑Style Load Icon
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
            .background(Color(UIColor.secondarySystemBackground))
            
            // Fortschrittsleiste
            if showProgress {
                Rectangle()
                    .fill(Color.blue)
                    .frame(height: 3)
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

