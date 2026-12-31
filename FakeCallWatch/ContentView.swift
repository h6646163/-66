import SwiftUI
import WatchConnectivity
struct ContentView: View {
    @State private var msg = "点我假来电"
    var body: some View {
        Button(msg) {
            if WCSession.default.isReachable {
                WCSession.default.sendMessage(["action":"fakeCall"], replyHandler: nil)
                msg = "已触发"
            } else { msg = "手机不在线" }
        }
        .onAppear {
            if WCSession.isSupported() {
                let s = WCSession.default
                s.delegate = WatchDelegate.shared
                s.activate()
            }
        }
    }
}
class WatchDelegate: NSObject, WCSessionDelegate {
    static let shared = WatchDelegate()
    func session(_ s: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {}
    func sessionDidBecomeInactive(_ s: WCSession) {}
    func sessionDidDeactivate(_ s: WCSession) {}
}
@main
struct FakeCallWatchApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}
