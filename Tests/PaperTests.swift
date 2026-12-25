import AppKit

// The paper and the real days. Every feed in here is made up, and nothing goes online, except with "./test.sh paper".

private let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
private func time(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, _ zone: String = "UTC") -> Date {
    var c = utc; c.timeZone = TimeZone(identifier: zone)!
    return c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}
private let noon = time(2027, 1, 20)
private let made = Feed(topic: .business, source: "The Pip Post", site: "example.com", url: "https://feeds.example.com/a.xml")
private func rss(_ items: String, head: String = "") -> Data { Data("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\(head)<rss version=\"2.0\" xmlns:media=\"m\" xmlns:atom=\"a\"><channel><title>The Pip Post</title><link>https://example.com</link>\(items)</channel></rss>".utf8) }
private func item(_ title: String, _ link: String = "https://example.com/a/1", _ date: String = "Wed, 20 Jan 2027 10:00:00 GMT", _ more: String = "") -> String { "<item><title>\(title)</title><link>\(link)</link><pubDate>\(date)</pubDate>\(more)</item>" }
private func titles(_ d: Data, _ f: Feed = made) -> [String] { Paper.read(d, f, noon).map(\.title) }

func paper() {
    reading(); hostile(); times(); straight(); mixing(); asking(); days()
}

private func reading() {
    let two = Paper.read(rss(item("Bakery opens a second shop on Main Street") + item("Town bank buys the old mill", "https://www.example.com/b/2?ref=rss", "Wed, 20 Jan 2027 06:30:00 -0500")), made, noon)
    check(two.map(\.title), ["Town bank buys the old mill", "Bakery opens a second shop on Main Street"], "newest first, whatever the zone")
    check(two.first?.link.absoluteString, "https://www.example.com/b/2?ref=rss", "the link as it is"); check(two.first?.source, "The Pip Post", "and who wrote it"); check(two.map { $0.ago(noon) }, ["30 min ago", "2 h ago"], "and when")
    let atom = Data("<feed xmlns=\"http://www.w3.org/2005/Atom\"><title>Post</title><entry><title type=\"html\">Mayor &amp;amp; council agree on a budget</title><link rel=\"self\" href=\"https://example.com/self\"/><link href=\"https://example.com/c/3\"/><published>2027-01-20T09:00:00Z</published><updated>2027-01-20T11:00:00.5Z</updated></entry></feed>".utf8)
    let a = Paper.read(atom, made, noon); check(a.map(\.title), ["Mayor & council agree on a budget"], "Atom too"); check(a.first?.link.path, "/c/3", "the link to the article"); check(a.first?.at, time(2027, 1, 20, 9), "when it came out, not when it was touched")
    check(titles(rss(item("<![CDATA[Ferry <b>company</b> AT&amp;T &#8217;s caf&eacute; &#x2014; sold]]>"))), ["Ferry company AT&T ’s café — sold"], "codes and tags become words")
    check(titles(rss(item("Harbor\n  reopens \t after &lt;i&gt;storm&lt;/i&gt;"))), ["Harbor reopens after storm"], "one line")
    check(titles(rss(item("Zoo welcomes two young otters", more(for: "<media:group><title>A caption that is not the headline</title></media:group><media:title>Nor is this one here</media:title>")))), ["Zoo welcomes two young otters"], "only its own title")
    check(titles(rss(item("Too short"))), [], "nothing tiny"); check(titles(rss(item(String(repeating: "long ", count: 40)))), [], "nothing endless, and nothing cut short")
    check(titles(rss(item("Prices 3 < 5 say the shops &amp; markets".replacingOccurrences(of: "<", with: "&lt;")))), ["Prices 3 < 5 say the shops & markets"], "a sign that is no tag stays")
    check(titles(rss(item("A headline with an &amp;unknowncode; inside"))), ["A headline with an &unknowncode; inside"], "words that only look like a code stay")
    check(titles(rss(item("A headline with &amp;thetasym; inside it"))), [], "a code it can't read is left out")
    check(titles(rss(item("Bridge\u{202E} opens\u{200B} on\u{2066} Friday\u{0007}".replacingOccurrences(of: "\u{7}", with: "")))), ["Bridge opens on Friday"], "nothing hides or turns the words around")
    check(titles(rss(item("Z\(String(repeating: "\u{0301}\u{0302}\u{0303}", count: 12))ealous town council meets today"))), [], "no towers of accents")
    check(titles(rss((0..<40).map { item("Story number \($0) of the long day", "https://example.com/s/\($0)") }.joined())).count, Paper.kept, "only a few are kept")
}
private func more(for s: String) -> String { "https://example.com/a/1</link><pubDate>Wed, 20 Jan 2027 10:00:00 GMT</pubDate>\(s)<link>" }

private func hostile() {
    let good = item("A perfectly good headline here")
    check(titles(rss(good, head: "<!DOCTYPE rss [<!ENTITY a \"boo\">]>")), [], "no feed gets to make up its own codes")
    check(titles(rss(item("&a; is in the headline today"), head: "<!DOCTYPE rss [<!ENTITY a SYSTEM \"file:///etc/hosts\">]>")), [], "or reach for a file")
    let laughs = "<!DOCTYPE l [<!ENTITY l0 \"ha\">" + (1..<12).map { n in "<!ENTITY l\(n) \"" + String(repeating: "&l\(n - 1);", count: 10) + "\">" }.joined() + "]>", start = Date()
    check(titles(rss(item("&l11; and so on and on"), head: laughs)), [], "or a billion laughs"); check(Date().timeIntervalSince(start) < 1, true, "and quickly")
    check(titles(Data("<?xml version=\"1.0\" encoding=\"UTF-16\"?><!DOCTYPE rss [<!ENTITY a \"boo\">]><rss><channel>\(good)</channel></rss>".data(using: .utf16)!)), [], "in any alphabet")
    check(titles(Data(rss(good + good).dropLast(40))), [], "half a feed is no feed"); check(titles(Data("<html><body>Please sign in</body></html>".utf8)), [], "nor is a page"); check(titles(Data()), [], "nor is nothing"); check(titles(Data((0..<4000).map { UInt8($0 % 251) })), [], "nor is noise")
    check(titles(rss(String(repeating: "<a>", count: 5000) + String(repeating: "</a>", count: 5000) + good)), [], "nothing bottomless")
    check(titles(rss(good) + Data(count: Fetch.limit)), [], "nothing huge")
    check(titles(rss(item("A headline with an enormous twin inside", "https://example.com/a", "Wed, 20 Jan 2027 10:00:00 GMT", "<description>" + String(repeating: "x", count: 900_000) + "</description>"))).count, 1, "a long article beside it does no harm")
    for bad in ["http://example.com/a", "https://example.com.evil.net/a", "https://evilexample.com/a", "https://evil.net/?example.com", "https://user:pass@example.com/a", "https://example.com:8443/a", "https://example.com@evil.net/a", "javascript:alert(1)", "file:///etc/passwd", "/a/1", "", "https://", "data:text/html,hi", "x-apple.systempreferences:com.apple"] {
        check(titles(rss(item("A perfectly good headline here", bad.replacingOccurrences(of: "&", with: "&amp;")))), [], "no link to \(bad)")
    }
    check(Paper.safe(" https://news.example.com/a ", made)?.host, "news.example.com", "the publisher's other addresses are fine")
    var part = made; part.only = ["money"]; check(Paper.safe("https://example.com/money/1", part) != nil, true, "the part asked for"); check(Paper.safe("https://example.com/moneyball/1", part), nil, "and no other")
    for (to, ok) in [("https://example.com/b", true), ("https://feeds.example.com/b", true), ("http://example.com/b", false), ("https://evil.net/b", false), ("file:///etc/passwd", false), ("ftp://example.com/b", false), ("https://example.com:81/b", false)] { check(Fetch.follows(URL(string: to), made), ok, "sent on to \(to)") }
    for f in Feed.all { check(URL(string: f.url)?.scheme, "https", "\(f.source) is asked safely") }
    for t in Topic.allCases { let n = Set(Feed.all.filter { $0.topic == t }.map(\.source)).count; check((2...4).contains(n), true, "\(t) has a few sources, not \(n)") }
    let c = Fetch.quiet, r = Fetch.request(URL(string: made.url)!)
    check(c.httpCookieStorage == nil && !c.httpShouldSetCookies && c.urlCache == nil && c.urlCredentialStorage == nil && c.identifier == nil, true, "no cookies and nothing kept"); check(c.timeoutIntervalForResource, 8, "eight seconds")
    check(r.allHTTPHeaderFields?.keys.sorted(), ["Accept", "Accept-Language", "User-Agent"], "says as little as it can"); check(r.value(forHTTPHeaderField: "User-Agent"), "NewsReader/1.0", "a name like any other"); check(r.url?.query, nil, "and nothing in the address")
}

private func times() {
    let want = time(2027, 1, 20, 15)
    for s in ["Wed, 20 Jan 2027 15:00:00 GMT", "Wed, 20 Jan 2027 15:00:00 +0000", "Wed, 20 Jan 2027 10:00:00 EST", "Wed, 20 Jan 2027 10:00:00 -0500", "20 Jan 2027 07:00:00 PST", "Wed, 20 Jan 2027 15:00 UT", "Wed, 20 Jan 2027 20:30:00 +0530", "Thu, 21 Jan 2027 00:00:00 +0900",
              "2027-01-20T15:00:00Z", "2027-01-20T15:00:00.000Z", "2027-01-20T10:00:00-05:00", " \n Wed, 20 Jan 2027 15:00:00 GMT "] { check(Paper.date(s), want, "the time in \(s)") }
    check(Paper.date("Tue, 20 Jul 2027 11:00:00 EDT"), time(2027, 7, 20, 15), "summer time")
    for s in ["", "yesterday", "Wed, 20 Jan 2027", "Wed, 20 Jan 2027 15:00:00", "Wed, 40 Jan 2027 15:00:00 GMT", "Wed, 20 Jan 2027 25:00:00 GMT", "2027-13-20T15:00:00Z", String(repeating: "9", count: 400)] { check(Paper.date(s), nil, "no time in \(s.prefix(30))") }
    func from(_ s: String) -> Int { titles(rss(item("A perfectly good headline here", "https://example.com/1", s))).count }
    check(from("Mon, 18 Jan 2027 11:00:00 GMT"), 0, "two days is old"); check(from("Mon, 18 Jan 2027 13:00:00 GMT"), 1, "a little less is not"); check(from("Wed, 20 Jan 2027 12:20:00 GMT"), 1, "a clock a little ahead"); check(from("Thu, 21 Jan 2027 12:00:00 GMT"), 0, "not tomorrow's")
    let h = Headline(title: "x", link: URL(string: "https://example.com")!, source: "s", at: noon, topic: .world)
    for (m, s) in [(-20, "just now"), (1, "just now"), (2, "2 min ago"), (59, "59 min ago"), (60, "1 h ago"), (119, "1 h ago"), (1439, "23 h ago"), (1440, "1 day ago"), (2879, "1 day ago")] { check(h.ago(noon.addingTimeInterval(Double(m) * 60)), s, "\(m) minutes") }
}

private func straight() {
    func news(_ t: String, _ link: String = "https://example.com/politics/1", _ tags: [String] = []) -> Bool { Paper.isNews(t, URL(string: link)!, tags) }
    for t in ["Senate passes the farm bill", "NVIDIA shares fall after the report", "NATO: allies agree on a plan", "FBI, IRS open an inquiry", "Judge: the sale can go ahead", "Watchmaker opens a plant in Ohio", "Livestock prices rise again", "Showers expected through Friday"] { check(news(t), true, "news: \(t)") }
    for t in ["Opinion: The bill is a mistake", "OPINION | The bill is a mistake", "Analysis: What the vote means", "Column - A bad week for the mayor", "WATCH: Mayor speaks to reporters", "Watch live: Mayor speaks", "Follow live: Final game of the year", "Storm hits the coast: live updates", "LIVE: Storm hits the coast",
              "IN PHOTOS | The biggest moon", "Why the vote matters", "How a town saved its library", "What to know about the vote", "Is the mayor in trouble? Voters weigh in", "SHOCKER: Mayor blocked by a judge", "MAYOR BLOCKED BY A JUDGE", "In defense of long lunches"] { check(news(t), false, "not news: \(t)") }
    for l in ["https://example.com/opinion/1", "https://example.com/politics/live-updates/1", "https://example.com/a/live-updates-storm-1", "https://example.com/video/1", "https://example.com/newshour/show/1", "https://example.com/Sponsored/1"] { check(news("Senate passes the farm bill", l), false, "not news: \(l)") }
    for t in ["Opinion", "fox/opinion", "Sponsored", "Live Blog", " Reviews "] { check(news("Senate passes the farm bill", "https://example.com/1", [t]), false, "not news: tag \(t)") }
}

private func mixing() {
    var n = 0
    func h(_ title: String, _ source: String, _ topic: Topic, _ hours: Double) -> Headline { n += 1; return Headline(title: title, link: URL(string: "https://\(source).com/\(n)")!, source: source, at: noon.addingTimeInterval(-hours * 3600), topic: topic) }
    let words = ["apples", "bridges", "candles", "dolphins", "engines", "ferries", "gardens", "harbors", "islands", "jackets"]
    func lots(_ source: String, _ topic: Topic, from: Double, _ count: Int = 6) -> [Headline] { (0..<count).map { h("\(source) \(topic) \(words[$0]) \(words[9 - $0]) \($0)", source, topic, from + Double($0) / 10) } }
    func tally(_ p: [Headline], _ of: (Headline) -> String) -> [String: Int] { Dictionary(p.map { (of($0), 1) }, uniquingKeysWith: +) }
    let two = Paper.mix(lots("a", .business, from: 0) + lots("b", .business, from: 5) + lots("c", .politics, from: 9) + lots("d", .politics, from: 12), now: noon)
    check(two.count, 5, "five at most"); check(tally(two) { "\($0.topic)" }, ["business": 3, "politics": 2], "topics take turns, however busy one is"); check(Set(tally(two, \.source).values), [1, 2], "so do sources")
    check(two.map(\.at), two.map(\.at).sorted(by: >), "and then the newest first")
    let six = Paper.mix(Topic.allCases.enumerated().flatMap { lots("s\($0.offset)", $0.element, from: Double($0.offset)) }, now: noon); check(Set(six.map(\.topic)).count, 5, "five topics when all are picked")
    check(Paper.mix([h("Old story of the long bridge", "a", .world, 30), h("New story of the small ferry", "a", .world, 20)], now: noon).map(\.title), ["New story of the small ferry", "Old story of the long bridge"], "today first")
    check(Paper.mix([h("Older story of the bridge", "a", .world, 49)], now: noon), [], "it gets old in memory too")
    let twins = Paper.mix([h("U.S. military will support border work with planes, AP reports", "a", .politics, 1), h("US military will support border work with planes and troops, memos say", "b", .politics, 2), h("Senate passes the farm bill", "b", .politics, 3), h("House passes the farm bill", "a", .politics, 4)], now: noon)
    check(twins.count, 3, "the same story once"); check(twins.first?.source, "a", "from whoever had it last")
    let link = URL(string: "https://example.com/1?a")!, one = Headline(title: "Town bank buys the mill", link: link, source: "a", at: noon, topic: .business), again = Headline(title: "Something else entirely now", link: URL(string: "https://example.com/1?b")!, source: "a", at: noon, topic: .world)
    check(Paper.same(one, again), true, "one link, one story"); check(Paper.mix([], now: noon), [], "nothing from nothing")
}

/// Who is asked, and when. The loader here only counts.
private func asking() {
    let id = "local.simpletimer.tests.paper", d = UserDefaults(suiteName: id)!; d.removePersistentDomain(forName: id); defer { d.removePersistentDomain(forName: id) }
    var now = noon, asked: [Feed] = [], session = false, answer: (Feed) -> Paper.Answer = { f in .data(rss(item("\(f.source) says the \(f.topic) news is good", "https://\(f.site)/\(f.only.first ?? "news")/1", "Wed, 20 Jan 2027 11:00:00 GMT"))) }
    let p = Paper(defaults: d)
    p.now = { now }; p.busy = { session }; p.load = { f, done in asked.append(f); done(answer(f)) }
    p.fetch(); p.breakBegan(); check(asked.count, 0, "no topic, no request"); check(p.offers, true, "but the question"); p.offerSeen(); p.workBegan(); check(p.offers, false, "gone with the break"); p.breakBegan(); check(p.offers, false, "and only once"); check(asked.count, 0, "still nothing")
    p.topics = [.politics, .business]; check(p.topics, [.business, .politics], "kept in order"); check(d.stringArray(forKey: "paper.topics"), ["business", "politics"], "and saved"); check(asked.count, 0, "picking asks nobody")
    session = true; p.fetch(); p.breakBegan(); check(asked.count, 0, "never while a session runs")
    session = false; p.breakBegan(); let first = asked.count
    check(first, Feed.all.filter { [.business, .politics].contains($0.topic) }.count, "each feed once"); check(Set(asked.map(\.topic)), [.business, .politics], "only what was picked"); check(p.page.count, 5, "five headlines"); check(Set(p.page.map(\.topic)).count, 2, "from both")
    now = noon.addingTimeInterval(3599); p.breakBegan(); p.fetch(); check(asked.count, first, "not again within the hour"); now = noon.addingTimeInterval(3600); p.fetch(); check(asked.count, first * 2, "after an hour, once more")
    asked = []; p.toggle(.science); p.fetch(); check(Set(asked.map(\.topic)), [.science], "a new topic asks only for itself")
    let had = asked.count; p.toggle(.science); check(p.page.contains { $0.topic == .science }, false, "taken off"); p.toggle(.science); p.fetch(); check(asked.count, had, "off and on does not ask twice")
    p.topics = []; check(p.page, [], "nothing stays without topics"); asked = []; now = noon.addingTimeInterval(90_000); p.breakBegan(); check(asked.count, 0, "off is off"); check(p.offers, false, "and does not ask again")
    // What fails shows nothing, and is not asked again and again.
    now = noon; p.topics = [.world]; answer = { _ in .nothing }; p.fetch(); check(p.page, [], "nothing came"); check(p.loading, false, "and it knows"); asked = []; p.fetch(); check(asked.count, 0, "a site that fails gets its hour too")
    now = noon.addingTimeInterval(4000); answer = { _ in .offline }; p.fetch(); asked = []; p.fetch(); check(asked.count, 3, "without a connection nobody was asked, so it tries again")
    var slow: [(Feed, (Paper.Answer) -> Void)] = [], told = 0; p.changed = { told += 1 }; p.load = { slow.append(($0, $1)) }; p.fetch(); p.fetch(); check(slow.count, 3, "asked once while it waits"); check(p.loading, true, "on its way"); check(told, 0, "nothing to show yet")
    for (f, done) in slow { done(f == slow[1].0 ? .nothing : .data(rss(item("\(f.source) has something new to say", "https://\(f.site)/\(f.only.first ?? "news")/2", "Wed, 20 Jan 2027 12:30:00 GMT")))) }
    check(told, 1, "told once, when all are in"); check(p.page.count, 2, "without the one that failed"); check(p.page.contains { $0.source == slow[1].0.source }, false, "nothing from it")
    slow[0].1(.data(rss(item("A second answer nobody asked for", "https://abcnews.com/news/3")))); check(p.page.count, 2, "one answer each")
    check(Paper(defaults: d).page, [], "headlines are never written down"); check(Set(d.persistentDomain(forName: id)!.keys), ["paper.topics", "paper.asked"], "only what you picked is")
    check([[], [.business], [.business, .politics], [.business, .world, .sports], Topic.allCases].map(TopicsButton.words), ["Off", "Business", "Business and US politics", "3 topics", "Every topic"], "in Settings")
}

private func days() {
    let ny = "America/New_York", all = Topic.allCases
    func line(_ d: Date, _ t: [Topic] = Topic.allCases, _ zone: String = "America/New_York") -> String { Moments.on(d, for: t, in: TimeZone(identifier: zone)!)?.line ?? "" }
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date { time(y, m, d, h, 0, ny) }
    check(line(at(2027, 1, 27)), "The Fed decides on interest rates today.", "a Fed day"); check(line(at(2027, 1, 26)), "Earnings season is on.", "not the day before"); check(line(at(2027, 10, 27)), "Earnings season is on.", "the October meeting decides no rate")
    check(line(at(2027, 1, 8)), "The jobs report for December comes out today.", "jobs"); check(line(at(2027, 5, 12)), "Inflation numbers for April come out today.", "inflation"); check(line(at(2027, 12, 10)), "Inflation numbers for November come out today.", "the last one")
    check(line(at(2027, 1, 3)), "The 120th Congress begins today.", "a new Congress"); check(line(at(2028, 1, 3)), "", "only every other year"); check(line(at(2029, 1, 3)), "The 121st Congress begins today.", "by rule"); check([111, 112, 113, 119, 122, 123, 124].map(Moments.ordinal), ["111th", "112th", "113th", "119th", "122nd", "123rd", "124th"], "in words")
    for (y, d) in [(2026, 3), (2028, 7), (2030, 5), (2032, 2), (2034, 7), (2036, 4)] { check(line(at(y, 11, d)), "It's Election Day.", "Election Day \(y)"); check(line(at(y, 11, d + 1), [.politics]), "", "for one day") }
    check(line(at(2027, 11, 2)), "It's Election Day in some states.", "an odd year"); check((2026...2060).allSatisfy { y in (1...30).filter { Moments.isElection(y, 11, $0) }.count == 1 }, true, "one every year")
    // Earnings season: three weeks of weekdays, four times a year.
    for (m, d, on) in [(1, 14, false), (1, 15, true), (1, 16, false), (1, 18, true), (2, 4, true), (2, 5, false), (4, 15, true), (7, 15, true), (8, 4, true), (8, 5, false), (10, 15, true), (11, 4, true), (11, 5, false), (12, 20, false), (3, 16, false)] { check(Moments.isEarnings(at(2027, m, d), TimeZone(identifier: ny)!), on, "earnings on \(m)/\(d)") }
    check((0..<366).filter { Moments.isEarnings(at(2027, 1, 1).addingTimeInterval(Double($0) * 86400), TimeZone(identifier: ny)!) }.count, 60, "sixty days a year")
    // Only what was picked.
    check(line(at(2027, 1, 27), []), "", "no topic, no moment"); check(line(at(2027, 1, 27), [.politics, .sports]), "", "business only"); check(line(at(2027, 1, 3), [.business]), "", "politics only"); check(line(at(2027, 11, 2), [.business]), "Earnings season is on.", "each its own")
    // The day is the one where you are, and it turns over at four.
    check(line(at(2027, 1, 28, 3)), "The Fed decides on interest rates today.", "still that night"); check(line(at(2027, 1, 28, 4)), "Earnings season is on.", "until four")
    check(line(time(2027, 1, 27, 12, 0, "Europe/London"), all, "Europe/London"), "The Fed decides on interest rates today.", "the same evening in London")
    check(line(time(2027, 1, 28, 12, 0, "Asia/Tokyo"), all, "Asia/Tokyo"), "The Fed decides on interest rates today.", "four in the morning in Tokyo"); check(line(time(2027, 1, 27, 12, 0, "Asia/Tokyo"), all, "Asia/Tokyo"), "Earnings season is on.", "so not the day before")
    check(line(time(2027, 1, 8, 12, 0, "Asia/Tokyo"), all, "Asia/Tokyo"), "The jobs report for December comes out today.", "half past ten at night in Tokyo"); check(line(time(2027, 1, 3, 12, 0, "Pacific/Auckland"), all, "Pacific/Auckland"), "The 120th Congress begins today.", "January 3 is January 3")
    // The copied dates: weekdays, in order, twelve a year, and nothing after they run out.
    var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: ny)!
    for (name, list) in [("Fed", Moments.fed), ("jobs", Moments.jobs), ("inflation", Moments.prices)] {
        check(list, list.sorted(), "\(name) in order")
        for s in list { let n = s.split(separator: "-").map { Int($0)! }, w = c.component(.weekday, from: at(n[0], n[1], n[2])); check((2...6).contains(w), true, "\(s) is a weekday"); if name == "Fed" { check(w, 4, "\(s) is a Wednesday") } }
    }
    check(Set(Moments.jobs.map { $0.prefix(7) }).count, 12, "jobs every month"); check(Set(Moments.prices.map { $0.prefix(7) }).count, 12, "inflation every month")
    var seen = Set<String>(), day = at(2028, 2, 1); while day < at(2040, 1, 1) { if let m = Moments.on(day, for: all, in: c.timeZone) { seen.insert(String(m.id.prefix { $0 != "-" })) }; day = c.date(byAdding: .day, value: 1, to: day)! }
    check(seen, ["congress", "election", "earnings"], "later only what goes by rule")
    let m = Moments.on(at(2027, 1, 27), for: all, in: c.timeZone)!; check(m.id, "fed-2027-01-27", "a name for the day"); check(m.link.host, "www.federalreserve.gov", "the official page"); check(m.look, .lights, "lights on the bank"); check(m.date, at(2027, 1, 27, 14), "at two in Washington")
}

/// The paper in the whole app, on pages behind everything else: who is asked when, and how each page looks. The news and the papers are made up.
func paperPictures(_ d: AppDelegate, _ shoot: (NSWindow, String) -> Void) {
    let clock = d.game.now, p = d.paper, t = d.today, saved = (p.load, d.openPage, p.now)
    var asked = 0, opened: [URL] = [], answers = true, hold = false
    let news: [(Topic, String, String, Double)] = [(.business, "Town bank buys the old mill for a new branch", "The Pip Post", 0.4), (.business, "Two bakeries agree to merge in the largest bread deal in the town's history, both owners say", "Harbor News", 2.2), (.politics, "Council passes a budget after a night of talks", "The Pip Post", 3.1),
                                                   (.politics, "Mayor and council agree on a new ferry, with votes from both sides of the river", "Hill Times", 5.4), (.business, "Shares in the paper mill rise for a third day", "Island Daily", 9), (.politics, "Six candidates enter the race for mayor", "Harbor News", 11)]
    p.feeds = news.enumerated().map { i, n in Feed(topic: n.0, source: n.2, site: "example.com", url: "https://example.com/feed/\(i)") }
    let stamp = ISO8601DateFormatter()
    p.load = { f, done in
        asked += 1
        let i = Int(f.url.split(separator: "/").last!)!, n = news[i]
        if hold { return }
        done(answers ? .data(rss(item(n.1, "https://example.com/story/\(i)", stamp.string(from: clock().addingTimeInterval(-n.3 * 3600))))) : .nothing)
    }
    d.openPage = { opened.append($0) }
    func all<T: NSView>(_: T.Type) -> [T] { func f(_ v: NSView) -> [T] { ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap(f) }; return f(t.window!.contentView!) }
    func has(_ title: String) -> Bool { all(SoftButton.self).contains { $0.title == title } || all(NSTextField.self).contains { $0.stringValue == title } }
    func press(_ title: String) { if let b = all(SoftButton.self).last(where: { $0.title == title }) { b.fire() } else { check("", title, "a button to press") } }
    let ask = "Want the paper on your break?"
    for k in ["paper.topics", "paper.asked"] { d.defaults.removeObject(forKey: k) }

    d.begin("25"); t.show(takeFocus: false); check(has(ask), false, "no question during a session"); check(all(FoldedPaper.self).count, 0, "and no paper")
    let worn = Backups.keys.map { d.defaults.object(forKey: $0) }
    d.begin("break"); if d.game.waiting > 0 { check(has(ask), false, "a present goes first") }
    while d.game.waiting > 0, let first = d.game.nextPresent?.inside.first { d.game.choose(first) }
    for (k, v) in zip(Backups.keys, worn) where !["pip.have", "pip.queue", "pip.opened"].contains(k) { d.defaults.set(v, forKey: k) }
    d.game.load(); t.refresh(); check(has(ask), true, "asked on a break"); shoot(t.window!, "paper-1asks")
    press("Pick topics"); shoot(t.window!, "paper-2topics"); press("Business"); press("US politics"); check(p.topics, [.business, .politics], "two topics"); shoot(t.window!, "paper-3picked")
    t.window!.appearance = NSAppearance(named: .darkAqua); shoot(t.window!, "paper-3dark"); t.window!.appearance = nil
    press("Done"); check(has(ask), false, "asked once"); check(all(FoldedPaper.self).count, 1, "the paper lies there"); check(asked, 0, "and nobody was asked yet"); shoot(t.window!, "paper-4folded")
    t.window!.appearance = NSAppearance(named: .darkAqua); shoot(t.window!, "paper-4dark"); t.window!.appearance = nil
    press("The paper"); check(asked, news.count, "opening it asks"); check(all(HeadlineRow.self).count, 5, "five headlines"); check(has("Enjoy the rest of your break."), true, "and the end"); shoot(t.window!, "paper-5open")
    let row = all(HeadlineRow.self)[1]; row.feel(near: true, down: false); t.window!.appearance = NSAppearance(named: .darkAqua); shoot(t.window!, "paper-5dark"); t.window!.appearance = nil; row.fire(); check(opened.map(\.path), ["/story/1"], "a click opens the article")
    press("Done"); check(all(FoldedPaper.self).count, 1, "folded again"); press("The paper"); check(asked, news.count, "not asked twice")
    // Work begins with the paper open: it goes away, and nothing can get it back.
    d.begin("25"); check(all(HeadlineRow.self).count, 0, "the paper goes away when work begins"); check(all(FoldedPaper.self).count, 0, "all of it")
    p.now = { clock().addingTimeInterval(4 * 3600) }
    t.read(); p.fetch(); d.togglePause(); t.read(); p.fetch(); check(asked, news.count, "nothing is asked during a session, running or paused"); check(all(HeadlineRow.self).count, 0, "or shown"); d.togglePause()
    d.begin("break"); check(asked, news.count * 2, "a break asks by itself"); check(all(FoldedPaper.self).count, 1, "and the paper is back")
    d.resetTimer(); t.refresh(); check(all(FoldedPaper.self).count, 1, "after a session too"); shoot(t.window!, "paper-6after")
    answers = false; p.now = { clock().addingTimeInterval(8 * 3600) }; press("The paper"); check(has("No paper today"), true, "nothing came"); shoot(t.window!, "paper-7none"); press("Done")
    hold = true; p.now = { clock().addingTimeInterval(12 * 3600) }; press("The paper"); check(has("On its way"), true, "still coming"); shoot(t.window!, "paper-8waiting"); press("Today"); check(all(FoldedPaper.self).count, 1, "the tab goes back too")
    t.window!.close()
    d.settings.show(takeFocus: false); shoot(d.settings.window!, "paper-9settings"); d.settings.window!.close()
    p.topics = []; t.show(takeFocus: false); check(all(FoldedPaper.self).count, 0, "off is off")
    (p.load, d.openPage, p.now) = saved; p.feeds = Feed.all
}

/// Asks the real sites once and says how many headlines each had.
func paperLive() {
    var left = Feed.all.count, lines: [Headline] = []
    for f in Feed.all {
        Fetch.go(f) { a in
            DispatchQueue.main.async {
                left -= 1
                guard case .data(let d) = a else { failures += 1; print("  \(f.topic) \(f.source): nothing came"); return }
                let all = FeedReader.read(d).count, good = Paper.read(d, f, Date())
                lines += good
                print("  \(f.topic) \(f.source): \(d.count / 1000) KB, \(all) items, \(good.count) to choose from")
            }
        }
    }
    let end = Date(timeIntervalSinceNow: 20)
    while left > 0, Date() < end { wait(0.1) }
    for t in [[Topic.business, .politics], [.technology, .world, .science, .sports]] {
        print("  A page of \(t.map(\.title).joined(separator: ", ")):")
        for h in Paper.mix(lines.filter { t.contains($0.topic) }, now: Date()) { print("    \(h.title) | \(h.source), \(h.ago(Date())) | \(h.link)") }
    }
    result("feed")
}
