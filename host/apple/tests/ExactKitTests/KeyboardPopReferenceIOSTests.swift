#if os(iOS)
import UIKit
import XCTest

/// PROBE (measurement in progress)
final class KeyboardPopReferenceIOSTests: XCTestCase {
    private var window: UIWindow?
    private var lines: [String] = []

    override func tearDown() {
        window?.endEditing(true)
        window?.isHidden = true
        window = nil
        super.tearDown()
    }

    private final class Screen: UIViewController {
        let field = UITextField()
        let pinned = UIView()
        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .systemBackground
            field.borderStyle = .roundedRect
            field.frame = CGRect(x: 20, y: 160, width: 200, height: 40)
            view.addSubview(field)
            pinned.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(pinned)
            NSLayoutConstraint.activate([
                pinned.topAnchor.constraint(equalTo: view.topAnchor),
                pinned.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                pinned.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                pinned.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            ])
        }
    }

    private final class Driver: NSObject, UINavigationControllerDelegate, UIViewControllerAnimatedTransitioning {
        var interactive = false, started = false, custom = true
        var onWillShow: ((UIViewController) -> Void)?
        let interaction = UIPercentDrivenInteractiveTransition()
        private var animator: UIViewPropertyAnimator?
        /// Whether the custom animation slides as UIKit's own pop does, else fades in place.
        var slides = false
        func navigationController(_ nav: UINavigationController, animationControllerFor operation: UINavigationController.Operation,
                                  from: UIViewController, to: UIViewController) -> UIViewControllerAnimatedTransitioning? { legacy ?? (custom ? self : nil) }
        var legacy: Legacy?
        func navigationController(_ nav: UINavigationController,
                                  interactionControllerFor animator: UIViewControllerAnimatedTransitioning) -> UIViewControllerInteractiveTransitioning? {
            interactive ? interaction : nil
        }
        func navigationController(_ nav: UINavigationController, willShow controller: UIViewController, animated: Bool) { onWillShow?(controller) }
        func transitionDuration(using context: UIViewControllerContextTransitioning?) -> TimeInterval { 0.2 }
        func animateTransition(using context: UIViewControllerContextTransitioning) { interruptibleAnimator(using: context).startAnimation() }
        func interruptibleAnimator(using context: UIViewControllerContextTransitioning) -> UIViewImplicitlyAnimating {
            if let animator { return animator }
            started = true
            let to = context.viewController(forKey: .to)!, view = context.view(forKey: .to)!
            let from = context.view(forKey: .from)!
            view.frame = context.finalFrame(for: to)
            let slides = slides
            if slides { context.containerView.insertSubview(view, belowSubview: from) } else { view.alpha = 0; context.containerView.addSubview(view) }
            let animator = UIViewPropertyAnimator(duration: 0.2, curve: .linear) {
                if slides { from.frame.origin.x = from.frame.width } else { view.alpha = 1 }
            }
            animator.addCompletion { [weak self] _ in
                self?.animator = nil
                context.completeTransition(!context.transitionWasCancelled)
            }
            self.animator = animator
            return animator
        }
    }

    private final class Legacy: NSObject, UIViewControllerAnimatedTransitioning {
        var started = false
        func transitionDuration(using context: UIViewControllerContextTransitioning?) -> TimeInterval { 0.2 }
        func animateTransition(using context: UIViewControllerContextTransitioning) {
            guard let to = context.viewController(forKey: .to), let view = context.view(forKey: .to) else { return context.completeTransition(false) }
            view.frame = context.finalFrame(for: to)
            view.alpha = 0
            context.containerView.addSubview(view)
            started = true
            UIView.animate(withDuration: 0.2, animations: { view.alpha = 1 }) { _ in context.completeTransition(!context.transitionWasCancelled) }
        }
    }

    private func spin(_ seconds: Double) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }
    private func until(_ what: String, _ seconds: Double = 10, _ done: () -> Bool) {
        let end = Date().addingTimeInterval(seconds)
        while !done(), Date() < end { spin(0.02) }
        if !done() { log("TIMEOUT \(what)") }
    }
    private func log(_ s: String) { lines.append(s); print("KPOP \(s)") }
    private func r(_ f: CGRect) -> String { String(format: "(%.1f %.1f %.1f %.1f)", f.minX, f.minY, f.width, f.height) }

    func testProbe() throws {
        guard let scene = hostedWindowScene() else { throw missing("scene", "the system keyboard needs the hosted app's window scene") }
        try plain(scene, handoff: "willShow")
        try plain(scene, handoff: "after")
        let out = "/private/tmp/claude-501/s/826427719878/scratchpad/keys/kpop4.txt"
        try lines.joined(separator: "\n").write(toFile: out, atomically: true, encoding: .utf8)
        print("KPOP wrote \(out)")
    }

    func testProbeScrolledPage() throws {
        guard let scene = hostedWindowScene() else { throw missing("scene", "the system keyboard needs the hosted app's window scene") }
        let window = UIWindow(windowScene: scene)
        window.frame = scene.coordinateSpace.bounds
        self.window = window
        let root = UIViewController()
        window.rootViewController = root
        window.makeKeyAndVisible()
        let page = UIScrollView(frame: root.view.bounds)
        page.contentInsetAdjustmentBehavior = .never
        root.view.addSubview(page)
        let child = Screen()
        root.addChild(child)
        child.view.frame = CGRect(x: 0, y: 0, width: page.bounds.width, height: 1600)
        page.addSubview(child.view)
        page.contentSize = child.view.frame.size
        child.didMove(toParent: root)
        // A second child lower in the page, clear of the keys at offset 0
        let low = Screen()
        root.addChild(low)
        low.view.frame = CGRect(x: 0, y: 1600, width: page.bounds.width, height: 600)
        page.addSubview(low.view)
        page.contentSize.height = 2200
        low.didMove(toParent: root)
        spin(0.3)
        var up = false
        let o = NotificationCenter.default.addObserver(forName: UIResponder.keyboardDidShowNotification, object: nil, queue: nil) { _ in up = true }
        defer { NotificationCenter.default.removeObserver(o) }
        func sample(_ at: String) {
            log("\(at): offset \(page.contentOffset.y) page \(r(page.frame)) child.guide \(r(child.view.keyboardLayoutGuide.layoutFrame)) child.pinned \(r(child.pinned.frame)) child.safe \(child.view.safeAreaInsets) low.guide \(r(low.view.keyboardLayoutGuide.layoutFrame)) low.pinned \(r(low.pinned.frame)) root.guide \(r(root.view.keyboardLayoutGuide.layoutFrame)) page.guide \(r(page.keyboardLayoutGuide.layoutFrame))")
        }
        sample("keys down")
        child.field.becomeFirstResponder()
        until("keys") { up }
        spin(0.5)
        sample("keys up")
        for y in [100.0, 300.0, 700.0, 1200.0, 0.0] {
            page.contentOffset.y = y
            sample("set offset \(y), before layout")
            window.layoutIfNeeded()
            sample("set offset \(y), laid out")
            spin(0.2)
            sample("set offset \(y), +200ms")
        }
        // The page ended at the keys, as a host that resizes the page does
        page.frame.size.height = root.view.keyboardLayoutGuide.layoutFrame.minY
        for y in [0.0, 100.0, 300.0, 700.0, 1200.0] {
            page.contentOffset.y = y
            window.layoutIfNeeded()
            spin(0.2)
            sample("page ends at keys, offset \(y)")
        }
        let out = "/private/tmp/claude-501/s/826427719878/scratchpad/keys/kpop.txt"
        try lines.joined(separator: "\n").write(toFile: out + ".scroll", atomically: true, encoding: .utf8)
    }

    /// A pop that is not interactive, by the legacy animator.
    private func plain(_ scene: UIWindowScene, handoff: String) throws {
        log("=== plain legacy pop, handoff \(handoff)")
        let window = UIWindow(windowScene: scene)
        window.frame = scene.coordinateSpace.bounds
        self.window = window
        let nav = UINavigationController(rootViewController: UIViewController())
        window.rootViewController = nav
        window.makeKeyAndVisible()
        let follow = UIView(frame: window.bounds)
        follow.isUserInteractionEnabled = false
        follow.keyboardLayoutGuide.usesBottomSafeArea = false
        follow.keyboardLayoutGuide.followsUndockedKeyboard = true
        let dependent = UIView()
        dependent.translatesAutoresizingMaskIntoConstraints = false
        follow.addSubview(dependent)
        NSLayoutConstraint.activate([dependent.topAnchor.constraint(equalTo: follow.keyboardLayoutGuide.topAnchor),
                                     dependent.leadingAnchor.constraint(equalTo: follow.keyboardLayoutGuide.leadingAnchor)])
        window.insertSubview(follow, at: 0)
        let a = Screen(), b = Screen()
        nav.pushViewController(a, animated: false)
        nav.pushViewController(b, animated: false)
        spin(0.3)
        b.field.becomeFirstResponder()
        until("B's keyboard") { follow.keyboardLayoutGuide.layoutFrame.height > 100 }
        spin(0.8)
        var prior = ""
        func sample(_ at: String) {
            let line = "A.guide \(a.viewIfLoaded?.window != nil ? r(a.view.keyboardLayoutGuide.layoutFrame) : "out") A.pinned \(r(a.pinned.frame)) window.follow \(r(follow.keyboardLayoutGuide.layoutFrame)) responder A \(a.field.isFirstResponder) B \(b.field.isFirstResponder) transition \(nav.transitionCoordinator != nil)"
            if line != prior { log("\(at): \(line)"); prior = line }
        }
        sample("at rest")
        let driver = Driver()
        driver.legacy = Legacy()
        driver.onWillShow = { controller in if controller === a, handoff == "willShow" { a.field.becomeFirstResponder() } }
        nav.delegate = driver
        nav.popViewController(animated: true)
        sample("pop called")
        if handoff == "after" { log("claim \(a.field.becomeFirstResponder())") }
        for i in 1...40 { spin(0.05); sample("+\(i * 50)ms") }
        nav.delegate = nil
        window.endEditing(true)
        spin(1)
        sample("editing ended")
        window.isHidden = true
        self.window = nil
        spin(0.3)
    }

    private func run(_ scene: UIWindowScene, slides: Bool, end: String, handoff: Bool, legacy: Bool, reclaim: Bool) throws {
        log("=== slides \(slides) end \(end) handoff \(handoff) legacy \(legacy) reclaim \(reclaim)")
        let window = UIWindow(windowScene: scene)
        window.frame = scene.coordinateSpace.bounds
        self.window = window
        let root = UIViewController()
        root.view.backgroundColor = .systemBackground
        let nav = UINavigationController(rootViewController: root)
        window.rootViewController = nav
        window.makeKeyAndVisible()
        // A window-filling guide pair, as a host would sample the keys for the whole window
        let follow = UIView(frame: window.bounds), dock = UIView(frame: window.bounds)
        for (probe, follows) in [(follow, true), (dock, false)] {
            probe.isUserInteractionEnabled = false
            probe.keyboardLayoutGuide.usesBottomSafeArea = false
            probe.keyboardLayoutGuide.followsUndockedKeyboard = follows
            let dependent = UIView()
            dependent.isHidden = true
            dependent.translatesAutoresizingMaskIntoConstraints = false
            probe.addSubview(dependent)
            NSLayoutConstraint.activate([
                dependent.topAnchor.constraint(equalTo: probe.keyboardLayoutGuide.topAnchor),
                dependent.leadingAnchor.constraint(equalTo: probe.keyboardLayoutGuide.leadingAnchor),
                dependent.widthAnchor.constraint(equalToConstant: 0), dependent.heightAnchor.constraint(equalToConstant: 0),
            ])
            window.insertSubview(probe, at: 0)
        }
        var notes: [String] = []
        let names: [(Notification.Name, String)] = [
            (UIResponder.keyboardWillShowNotification, "willShow"), (UIResponder.keyboardDidShowNotification, "didShow"),
            (UIResponder.keyboardWillHideNotification, "willHide"), (UIResponder.keyboardDidHideNotification, "didHide"),
            (UIResponder.keyboardWillChangeFrameNotification, "willChangeFrame"), (UIResponder.keyboardDidChangeFrameNotification, "didChangeFrame"),
        ]
        var up = false
        let observers = names.map { name, label in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] n in
                guard let self else { return }
                if label == "didShow" { up = true }
                if label == "didHide" { up = false }
                let begin = (n.userInfo?[UIResponder.keyboardFrameBeginUserInfoKey] as? CGRect).map(self.r) ?? "-"
                let endFrame = (n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect).map(self.r) ?? "-"
                let d = n.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? -1
                notes.append("\(label) begin \(begin) end \(endFrame) duration \(d)")
            }
        }
        defer { observers.forEach(NotificationCenter.default.removeObserver) }
        let a = Screen(), b = Screen()
        a.title = "A"; b.title = "B"
        nav.pushViewController(a, animated: false)
        nav.pushViewController(b, animated: false)
        spin(0.3)
        a.field.keyboardType = .numberPad
        b.field.becomeFirstResponder()
        until("B's keyboard") { up }
        spin(0.5)
        func sample(_ at: String) {
            for n in notes { log("  note \(n)") }
            notes = []
            let aGuide = a.viewIfLoaded?.window != nil ? r(a.view.keyboardLayoutGuide.layoutFrame) : "out"
            let bGuide = b.viewIfLoaded?.window != nil ? r(b.view.keyboardLayoutGuide.layoutFrame) : "out"
            let aFrame = a.viewIfLoaded.map { r($0.convert($0.bounds, to: nil)) } ?? "-"
            let bFrame = b.viewIfLoaded?.window != nil ? r(b.view.convert(b.view.bounds, to: nil)) : "out"
            let bPresented = b.viewIfLoaded?.layer.presentation().map { r($0.frame) } ?? "-"
            var hosts: [String] = []
            func walk(_ v: UIView, _ depth: Int) {
                let name = String(describing: type(of: v))
                if name.contains("InputSetHostView") || name.contains("KeyboardScene") || name.contains("InputSetContainerView") {
                    hosts.append("\(name) \(r(v.convert(v.bounds, to: nil))) presented \(v.layer.presentation().map { r($0.frame) } ?? "-") hidden \(v.isHidden)")
                }
                if depth < 8 { v.subviews.forEach { walk($0, depth + 1) } }
            }
            for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
                for w in scene.windows where w !== window { hosts.append("window \(type(of: w)) \(r(w.frame))"); walk(w, 0) }
            }
            log("\(at) hosts: \(hosts.joined(separator: "; "))")
            log("\(at): A.guide \(aGuide) A.pinned \(r(a.pinned.frame)) A.view \(aFrame) B.guide \(bGuide) B.view \(bFrame) B.presented \(bPresented) window.follow \(r(follow.keyboardLayoutGuide.layoutFrame)) window.dock \(r(dock.keyboardLayoutGuide.layoutFrame)) nav.guide \(r(nav.view.keyboardLayoutGuide.layoutFrame)) bar \(r(nav.navigationBar.frame)) responder A \(a.field.isFirstResponder) B \(b.field.isFirstResponder) percent \(String(describing: nav.transitionCoordinator?.percentComplete))")
        }
        sample("at rest, B editing")
        let driver = Driver()
        driver.slides = slides
        if legacy { driver.legacy = Legacy() }
        driver.onWillShow = { controller in
            if controller === a, handoff { a.field.becomeFirstResponder() }
            if controller === b { b.field.becomeFirstResponder() }
        }
        nav.delegate = driver
        driver.interactive = true
        nav.popViewController(animated: true)
        until("the interactive pop to begin") { nav.transitionCoordinator?.isInteractive == true && (driver.started || driver.legacy?.started == true) }
        sample("pop begun")
        if reclaim { log("reclaim \(a.field.becomeFirstResponder())"); sample("reclaimed") }
        for percent in [0.1, 0.35] {
            driver.interaction.update(percent)
            sample("update \(percent)")
            for i in 1...6 { spin(0.1); sample("update \(percent) +\(i * 100)ms") }
        }
        var finished = false
        nav.transitionCoordinator?.animate(alongsideTransition: nil) { _ in finished = true }
        if end == "complete" { driver.interaction.finish() } else { driver.interaction.cancel() }
        for i in 1...10 { spin(0.05); sample("\(end) +\(i * 50)ms finished \(finished)") }
        until("the pop to end") { finished && nav.transitionCoordinator == nil }
        for i in 1...6 { spin(0.2); sample("ended +\(i * 200)ms") }
        nav.delegate = nil
        window.endEditing(true)
        until("the keyboard down") { !up }
        for n in notes { log("  note \(n)") }
        window.isHidden = true
        self.window = nil
        spin(0.3)
    }
}
#endif
