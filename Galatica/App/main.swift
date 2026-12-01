import AppKit
import SpriteKit

final class GameView: SKView {
    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with event: NSEvent) {
        (scene as? GameScene)?.handleKey(event.keyCode, down: true, repeating: event.isARepeat)
    }
    override func keyUp(with event: NSEvent) { (scene as? GameScene)?.handleKey(event.keyCode, down: false) }
    override func flagsChanged(with event: NSEvent) { super.flagsChanged(with: event) }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        if (scene as? GameScene)?.mode == .title { (scene as? GameScene)?.startGame() }
    }
    // Keep arrow keys in the game rather than AppKit's text-navigation system.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command) || event.modifierFlags.contains(.control) { return super.performKeyEquivalent(with: event) }
        return false
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: NSWindow!
    var game: GameScene!
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        installMenus()
        let available = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1024, height: 900)
        let height = min(900, available.height - 65), width = height * 2 / 3
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Galática"; window.minSize = NSSize(width: 360, height: 540)
        window.collectionBehavior = [.fullScreenPrimary]; window.delegate = self
        window.backgroundColor = .black
        let view = GameView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        view.preferredFramesPerSecond = 60; view.ignoresSiblingOrder = true
        #if DEBUG
        view.showsFPS = ProcessInfo.processInfo.arguments.contains("--show-fps")
        view.showsNodeCount = view.showsFPS
        #endif
        view.setAccessibilityLabel("Galática, jogo arcade espacial")
        view.setAccessibilityHelp("Enter inicia. Setas ou A e D movem. Espaço dispara. P pausa. M altera o áudio.")
        game = GameScene(size: CGSize(width: 480, height: 720)); game.scaleMode = .aspectFit
        window.contentView = view; view.presentScene(game)
        window.center(); window.makeKeyAndOrderFront(nil); window.makeFirstResponder(view)
        NSApp.activate(ignoringOtherApps: true)
        NSApp.applicationIconImage = NSImage(cgImage: PixelArt.shared.texture("player").cgImage(), size: NSSize(width: 128, height: 128))
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--smoke-test") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { self.game.runSmokeTests() }
        }
        #endif
    }
    func installMenus() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu(); appItem.submenu = appMenu
        appMenu.addItem(withTitle: "Sobre Galática", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Sair do Galática", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let gameItem = NSMenuItem(); main.addItem(gameItem)
        let gameMenu = NSMenu(title: "Jogo"); gameItem.submenu = gameMenu
        let newGame = gameMenu.addItem(withTitle: "Nova partida", action: #selector(newGameAction), keyEquivalent: "n"); newGame.target = self
        let pause = gameMenu.addItem(withTitle: "Pausar / continuar", action: #selector(pauseAction), keyEquivalent: "p"); pause.target = self
        let viewItem = NSMenuItem(); main.addItem(viewItem)
        let viewMenu = NSMenu(title: "Visualizar"); viewItem.submenu = viewMenu
        let fullscreen = viewMenu.addItem(withTitle: "Alternar tela cheia", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fullscreen.keyEquivalentModifierMask = [.control, .command]
        NSApp.mainMenu = main
    }
    @objc func newGameAction() { game.startGame() }
    @objc func pauseAction() { game.togglePause() }
    func windowDidResignKey(_ notification: Notification) { game.lostFocus() }
    func applicationDidResignActive(_ notification: Notification) { game.lostFocus() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) { game?.persistRecord() }
}

let app = NSApplication.shared
let appDelegate = AppDelegate()
app.delegate = appDelegate
app.run()
