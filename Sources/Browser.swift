import AppKit

/// The two families of browsers and what to ask them: which page is in front, and to bring one back.
/// Plain Apple Events, without going through a script. Only the address is read, never the page.
enum Browser {
    case chrome, safari

    static let known: [String: Browser] = [
        "com.google.Chrome": .chrome, "com.google.Chrome.beta": .chrome, "com.google.Chrome.canary": .chrome, "com.brave.Browser": .chrome,
        "com.microsoft.edgemac": .chrome, "com.vivaldi.Vivaldi": .chrome, "company.thebrowser.Browser": .chrome, "company.thebrowser.dia": .chrome,
        "com.apple.Safari": .safari,
    ]

    /// The names Apple Events have for things.
    private var url: String { self == .chrome ? "URL " : "pURL" }
    private var tab: String { self == .chrome ? "CrTb" : "bTab" }
    private var front: String { self == .chrome ? "acTa" : "cTab" }

    /// The address of the page in front. `denied` when the Mac was told not to let us see it.
    func address(_ pid: pid_t) -> (String?, denied: Bool) {
        do { return (try Self.send(AEEventID(kAEGetData), question, to: pid)?.stringValue, false) }
        catch { return (nil, (error as NSError).code == errAEEventNotPermitted) }
    }
    /// "URL of active tab of front window".
    var question: NSAppleEventDescriptor { Self.property(url, of: Self.property(front, of: Self.window(1))) }

    /// Finds the tab showing this page and puts it, and its window, in front. False if it is not open any more.
    func choose(_ address: String, _ pid: pid_t) -> Bool {
        func get(_ what: NSAppleEventDescriptor) -> NSAppleEventDescriptor? { (try? Self.send(AEEventID(kAEGetData), what, to: pid)) ?? nil }
        func set(_ what: NSAppleEventDescriptor, _ value: NSAppleEventDescriptor) -> Bool { ((try? Self.send(AEEventID(kAESetData), what, to: pid, value)) ?? nil) != nil }
        let every = Self.every
        for i in 1...12 {
            let window = Self.window(i)
            guard let list = get(Self.property(url, of: Self.object(tab, "indx", every, of: window))) else { break }
            guard list.numberOfItems > 0, let j = (1...list.numberOfItems).first(where: { list.atIndex($0)?.stringValue == address }) else { continue }
            guard self == .chrome ? set(Self.property("acTI", of: window), .init(int32: Int32(j)))
                                  : set(Self.property("cTab", of: window), Self.object("bTab", "indx", .init(int32: Int32(j)), of: window)) else { return false }
            if i > 1 { _ = set(Self.property("pidx", of: window), .init(int32: 1)) }
            return true
        }
        return false
    }

    /// Sends every tab that `page` has an answer for to that answer, in every window. A browser keeps all its profiles in one program,
    /// so this is all of them, private windows included. `front` is the address of the tab in front, if that was one.
    func turnAway(_ pid: pid_t, _ page: (String) -> String?) -> (front: String?, denied: Bool) {
        func get(_ what: NSAppleEventDescriptor) -> NSAppleEventDescriptor? { (try? Self.send(AEEventID(kAEGetData), what, to: pid)) ?? nil }
        func list(_ d: NSAppleEventDescriptor?) -> [NSAppleEventDescriptor] { d.map { d in d.numberOfItems > 0 ? (1...d.numberOfItems).compactMap(d.atIndex) : [] } ?? [] }
        let every = Self.every, windows: [NSAppleEventDescriptor]
        do { windows = list(try Self.send(AEEventID(kAEGetData), Self.property(url, of: Self.object(tab, "indx", every, of: Self.object("cwin", "indx", every, of: .null()))), to: pid)) }
        catch { return (nil, (error as NSError).code == errAEEventNotPermitted) }
        guard windows.contains(where: { list($0).contains { $0.stringValue.flatMap(page) != nil } }) else { return (nil, false) } // almost always
        let inFront = address(pid).0
        for i in 1...windows.count {
            let addresses = list(windows[i - 1])
            guard addresses.contains(where: { $0.stringValue.flatMap(page) != nil }) else { continue }
            var tabs: [NSAppleEventDescriptor]
            if self == .chrome { // by number, which stays right when tabs or windows change places
                guard let id = get(Self.property("ID  ", of: Self.window(i))) else { continue }
                let window = Self.object("cwin", "ID  ", id, of: .null())
                tabs = list(get(Self.property("ID  ", of: Self.object(tab, "indx", every, of: window)))).map { Self.object(tab, "ID  ", $0, of: window) }
            } else { tabs = addresses.indices.map { Self.object(tab, "indx", .init(int32: Int32($0 + 1)), of: Self.window(i)) } }
            for t in tabs { // asked once more right before, so no other page is ever lost
                guard let now = get(Self.property(url, of: t))?.stringValue, let to = page(now) else { continue }
                _ = try? Self.send(AEEventID(kAESetData), Self.property(url, of: t), to: pid, .init(string: to))
            }
        }
        return (inFront.flatMap { page($0) == nil ? nil : $0 }, false)
    }

    // MARK: Apple Events

    private static var every: NSAppleEventDescriptor { var all = code("all ").bigEndian; return NSAppleEventDescriptor(descriptorType: code("abso"), bytes: &all, length: 4)! }

    private static func code(_ s: String) -> OSType { s.utf8.reduce(0) { $0 << 8 | OSType($1) } }
    private static func object(_ want: String, _ form: String, _ data: NSAppleEventDescriptor, of parent: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
        let r = NSAppleEventDescriptor.record()
        r.setDescriptor(.init(typeCode: code(want)), forKeyword: code("want"))
        r.setDescriptor(.init(enumCode: code(form)), forKeyword: code("form"))
        r.setDescriptor(data, forKeyword: code("seld"))
        r.setDescriptor(parent, forKeyword: code("from"))
        return r.coerce(toDescriptorType: code("obj "))!
    }
    private static func window(_ i: Int) -> NSAppleEventDescriptor { object("cwin", "indx", .init(int32: Int32(i)), of: .null()) }
    private static func property(_ name: String, of parent: NSAppleEventDescriptor) -> NSAppleEventDescriptor { object("prop", "prop", .init(typeCode: code(name)), of: parent) }

    /// The answer, or an empty one for a request that has none. Nil when the browser could not do it.
    private static func send(_ id: AEEventID, _ thing: NSAppleEventDescriptor, to pid: pid_t, _ value: NSAppleEventDescriptor? = nil) throws -> NSAppleEventDescriptor? {
        let e = NSAppleEventDescriptor(eventClass: AEEventClass(kAECoreSuite), eventID: id, targetDescriptor: .init(processIdentifier: pid),
                                       returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        e.setParam(thing, forKeyword: keyDirectObject)
        if let value { e.setParam(value, forKeyword: code("data")) }
        let r = try e.sendEvent(options: [.waitForReply], timeout: 2)
        guard r.paramDescriptor(forKeyword: code("errn")) == nil else { return nil }
        return r.paramDescriptor(forKeyword: keyDirectObject) ?? .null()
    }
}
