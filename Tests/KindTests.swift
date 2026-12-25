import AppKit

/// Kinds of work: the building for a name, and the kind in what was typed.
func kinds() {
    for (name, want) in [
        ("LSAT", "courthouse"), ("anatomy", "hospital"), ("thesis", "library"), ("leetcode", "lab"), ("pottery", "workshop"), ("Spanish", "balloon"), ("Bio 201", "lab"), ("Calc II", "school"), ("Econ 101", "school"),
        ("Law school", "courthouse"), ("Med School", "hospital"), ("Nursing", "hospital"), ("Grad school apps", "school"), ("Physics", "lab"), ("Orgo", "lab"), ("Résumé", "hall"), ("resume,", "hall"), ("Recruiting", "hall"), ("IB recruiting", "bank"),
        ("Investment banking", "bank"), ("Taxes", "bank"), ("Real estate", "bank"), ("My startup", "shop"), ("Etsy shop", "shop"), ("Marketing", "shop"), ("Client work", "tower"), ("Meetings", "tower"), ("Emails", "tower"), ("My novel", "lighthouse"),
        ("Blog", "lighthouse"), ("Screenplay", "lighthouse"), ("Essays", "lighthouse"), ("Guitar", "studio"), ("Podcast", "studio"), ("Choir", "studio"), ("Marathon", "gym"), ("Yoga", "gym"), ("Running", "gym"), ("Laundry", "home"), ("Chores", "home"),
        ("Wedding", "home"), ("Knitting", "workshop"), ("Robotics club", "workshop"), ("Woodworking", "workshop"), ("3D printing", "workshop"), ("Baking", "cafe"), ("Meal prep", "cafe"), ("Garden", "greenhouse"), ("Houseplants", "greenhouse"),
        ("Dance", "theater"), ("Theatre", "theater"), ("Improv", "theater"), ("Soccer", "stadium"), ("Swim team", "stadium"), ("Golf", "stadium"), ("Grading", "school"), ("Lesson plans", "school"), ("Figma", "castle"), ("UX", "castle"), ("Art", "castle"),
        ("Case Club", "hall"), ("Church", "hall"), ("Volunteering", "hall"), ("Student council", "hall"), ("Chess", "castle"), ("Meditation", "lighthouse"), ("Side hustle", "cabin"), ("Python", "lab"), ("Data science", "lab"), ("IT", "lab"),
        ("Reading", "library"), ("Book club", "library"), ("Dissertation", "library"), ("Moot court", "courthouse"), ("Paralegal", "courthouse"), ("MCAT", "hospital"), ("Med. notes", "hospital"), ("Self-care", "home"), ("Self care", "home"),
        ("Medical writing", "lighthouse"), ("Music theory", "studio"), ("Art history", "castle"), ("Book proposal", "lighthouse"), ("Language exchange", "balloon"), ("Français", ""), ("Duolingo", "balloon"),
        // These say nothing about what it is.
        ("Zebra", ""), ("Atlas", ""), ("Tuesday", ""), ("Max", ""), ("it", ""), ("Stuff", ""), ("", ""), ("🎈", ""), ("The big one", ""), ("Q4", ""),
    ] as [(String, String)] { check(Kind.building(for: name) ?? "", want, "building for “\(name)”") }

    // Every picture is there, and the ready-made ones get their own.
    let pictures = Set(Game.buildings.map(\.icon))
    for k in Kind.all { check(pictures.contains(k.icon) && (k.other.map(pictures.contains) ?? true), true, "a building for \(k.name)") }
    let offer = Kind.offered()
    check(offer.count, Kind.common.count + Kind.more.count, "all of them are on offer"); check(Set(offer.map(\.name)).count, offer.count, "each once"); check(Set(offer.prefix(12).map(\.icon)).count, 12, "twelve different ones first")
    check(offer.allSatisfy { $0.name.count <= 12 }, true, "short names")
    for l in offer { check(Kind.building(for: l.name) != nil, true, "\(l.name) is a word it knows") }
    check(Kind.offered(besides: [Label(name: "Reading", icon: "library")]).first { $0.name == "Research" }?.icon, "lab", "two that look the same never stand together")

    let d = UserDefaults(suiteName: "local.simpletimer.tests.kinds")!; d.removePersistentDomain(forName: "local.simpletimer.tests.kinds")
    let g = Game(defaults: d)
    func means(_ typed: String, _ want: String, _ rest: String? = nil) {
        let p = g.purpose(in: typed); var got = "none"
        if case .label(let l)? = p?.0 { got = l.name } else if case .rest? = p?.0 { got = "break" }
        check(got, want, "“\(typed)” is for")
        if let rest { check(p?.rest, rest, "what is left of “\(typed)”") }
    }
    g.setLabels(["Classes", "Work", "Law", "Fitness", "Writing", "Coding", "Atlas website", "Side project"].map { n in Label(name: n, icon: "home") })
    g.label = g.labels[1]
    means("45 min homework", "Classes", "45 min"); means("25 for homework", "Classes"); means("lsat 1h", "Law", "1h"); means("30 lsat practice test", "Law"); means("25 essay", "Writing"); means("chem homework 45", "Classes")
    means("30 run", "Fitness", "30"); means("run 30 min", "Fitness"); means("gym 1h", "Fitness"); means("leetcode 45", "Coding"); means("atlas 25", "Atlas website", "25"); means("25 atlas emails", "Atlas website"); means("45 work", "Work", "45"); means("work until 3pm", "Work", "until 3pm")
    means("25 min side project", "Side project"); means("emails 15", "Work"); means("15 min emails", "Work"); means("#law 20", "Law", "20"); means("25 min of coding", "Coding"); means("study 50 minutes", "Classes")
    means("10 min break", "break", "10 min"); means("coffee break 5", "break"); means("break", "break")
    // Not everything with a word in it is about that word.
    for t in ["run the numbers", "25 run the model again", "book flights", "25 read the contract with Dana", "write back to mom", "draft the budget", "practice what to say", "25 plan the launch", "plan the week", "25", "banana", "call the bank", "until noon", "25 shop for a coat", "sat with it for 10 min", "make the case for hiring", "25 act on feedback", "work on it", "25 work on the plan", "test the oven"] { means(t, "none") }
    means("break down the case 25", "none"); means("25 break even analysis", "none")
    means("finish law school essay", "Law"); means("law review 30", "Law"); means("25 blog post", "Writing"); means("debug the site", "Coding"); means("25 website", "Atlas website")
    // Close beats broad, and what is on now wins a tie.
    g.setLabels([Label(name: "School", icon: "school"), Label(name: "Spanish", icon: "balloon"), Label(name: "Guitar", icon: "studio"), Label(name: "Piano", icon: "castle"), Label(name: "Home", icon: "home")])
    means("spanish homework 30", "Spanish"); means("math homework 30", "School"); means("30 min vocab", "Spanish"); means("music 20", "Guitar"); g.label = g.labels[3]; means("music 20", "Piano"); means("piano 20", "Piano"); means("guitar 20", "Guitar"); means("laundry 20", "Home")
    g.label = g.labels[0]; means("lsat 45", "School"); means("thesis 45", "School"); means("25 finish problem set 3", "School")
    // A goal keeps its words.
    for (t, aim) in [("25 outline the essay", "outline the essay"), ("45 min school homework", "none"), ("30 math homework", "none"), ("finish problem set 3", "finish problem set 3"), ("25 study for the midterm", "study for the midterm"), ("25 write lab report", "write lab report")] { check(splitAim(t, g)?.aim ?? "none", aim, "goal in “\(t)”") }

    // A kind and a number is that long, not a goal called "Laundry 40".
    for t in ["laundry 40", "lsat 35", "school - 25", "essay for 45", "piano in 20"] { check(splitAim(t, g)?.aim ?? "none", "none", "no goal in \(t)") }
    check(splitAim("open laundry", g)?.aim ?? "none", "none", "a kind that counts up"); check(splitAim("open outline the essay", g)?.aim ?? "none", "outline the essay", "a goal that counts up")

    // Another name keeps the building, the past and the place in the row.
    g.label = g.labels[1]; _ = g.finish(worked: 1500); g.label = g.labels[0]; _ = g.finish(worked: 1500)
    check(g.rename(g.labels[1], "  Español  2 ")?.name, "Español 2", "renamed"); check(g.labels[1].icon, "balloon", "same building"); check(g.sessions.map(\.label), ["Español 2", "School"], "what was done moves along"); check(g.label.name, "School", "the one on now stays")
    check(g.rename(g.labels[0], "Uni")?.name, "Uni", "renaming the one that is on"); check(g.label.name, "Uni", "it stays on"); check(g.rename(g.labels[0], "home") == nil, true, "no two alike"); check(g.rename(g.labels[0], " ") == nil, true, "no empty name"); check(g.rename(g.labels[0], "UNI")?.name, "UNI", "only the case")
    check(Game(defaults: d).labels.map(\.name), ["UNI", "Español 2", "Guitar", "Piano", "Home"], "kept"); check(Game(defaults: d).sessions.map(\.label), ["Español 2", "UNI"], "sessions too")
    g.addLabel("LSAT"); check(g.labels.last?.icon, "courthouse", "a new one gets its building by itself")

    var slow = 0.0
    for t in [String(repeating: "work on the law of the home run ", count: 40), "25 outline the essay for class"] { let a = DispatchTime.now().uptimeNanoseconds; _ = g.purpose(in: t); slow = max(slow, Double(DispatchTime.now().uptimeNanoseconds - a) / 1e6) }
    print(String(format: "  finding the kind of work takes %.2f ms at most", slow))
    d.removePersistentDomain(forName: "local.simpletimer.tests.kinds")
}

/// What Pip calls you, the town's name, what comes next and records.
func personal() {
    for (full, want) in [("Alex Morgan", "Alex"), ("alex", "Alex"), ("Rivera, Ana", "Ana"), ("Dr. Jo Lee", "Jo"), ("Ana María Ruiz", "Ana"), ("ALEXANDRA P", "Alexandra"), ("JP Smith", "JP"), ("Jean-Luc P", "Jean-Luc"), ("Admin", ""), ("Guest User", ""), ("The Morgans", ""), ("user1", ""), ("", ""), ("  ", ""),
                         ("MacBook Pro", ""), ("a", ""), ("Zoë", "Zoë"), ("李 小龙", ""), ("O'Neil Shaw", "O'Neil")] { check(Game.firstName(full), want, "first name in “\(full)”") }
    let d = UserDefaults(suiteName: "local.simpletimer.tests.personal")!; d.removePersistentDomain(forName: "local.simpletimer.tests.personal")
    var utc = Calendar(identifier: .gregorian); utc.timeZone = .gmt
    let g = Game(defaults: d, calendar: utc)
    var clock = utc.date(from: DateComponents(year: 2027, month: 3, day: 3, hour: 9))!
    g.now = { clock }
    check(g.you, nil, "never asked"); check(g.hello, g.greeting, "no name, no comma"); g.you = "  Alex  "; check(g.you, "Alex", "tidy"); check(g.hello, "Good morning, Alex", "said hello"); g.you = ""; check(g.you, "", "would rather not say"); check(g.hello, "Good morning", "then it is left out")
    check(g.townName, "Your camp", "a town with no name"); g.townNamed = " Pip   Harbor "; check(g.townName, "Pip Harbor", "named"); check(g.townSize, "camp", "its size is still known"); g.townNamed = " "; check(g.townNamed, nil, "and back"); check(g.townName, "Your camp", "as before")

    // Something close by, and never what it is.
    check(g.soon(), "The next one brings a present", "the first present"); check(g.soon(now: true), "This one brings a present", "while it runs")
    func work(_ min: Double) -> String? { let s = g.finish(worked: min * 60)!; clock += 3600; return g.record(s) }
    check(work(25), nil, "a first is not a record"); g.size = .medium
    for t in [g.soon(), g.soon(now: true)] { check(t.map { s in Extra.all.contains { s.contains($0.words) } || Gift.everything.contains { s.contains($0.title) } } ?? false, false, "nothing is given away") }
    for _ in 0..<3 { _ = work(25) }
    clock += 86400
    for (i, m) in [25, 25, 25].enumerated() { check(work(Double(m)), nil, "nothing special \(i)") }
    check(work(50), "Your longest one yet", "the longest"); check(work(50), "Your biggest day yet", "more than ever in one day"); check(work(50.5), nil, "a few seconds more is no record")
    check(g.presentIn, nil, "nothing is promised while one is waiting"); while g.waiting > 0, let one = g.nextPresent?.inside.first { g.choose(one) }
    let far = g.sessions.count; g.size = .light; check(g.presentIn.map { $0 > 0 } ?? false, true, "a present is still to come after \(far)")
    check(g.soon(), g.presentIn.map { $0 <= g.newsIn ?? 99 } == true ? (g.presentIn == 1 ? "The next one brings a present" : "A present in \(g.presentIn!) more") : g.soon(), "what is next")

    // A postcard for each month, by the same days as everything else: until 4 in the morning it is still yesterday.
    d.removePersistentDomain(forName: "local.simpletimer.tests.personal")
    let p = Game(defaults: d, calendar: utc)
    var at = utc.date(from: DateComponents(year: 2027, month: 1, day: 30, hour: 9))!
    p.now = { at }
    check(p.newPostcard() == nil, true, "nothing to look back on yet"); check(p.postcardNow == nil, true, "and nothing this month")
    p.setLabels([Label(name: "My secret plan", icon: "shop"), Label(name: "Law", icon: "courthouse")]); p.label = p.labels[0]; _ = p.finish(worked: 1500); _ = p.finish(worked: 1500); p.label = p.labels[1]; _ = p.finish(worked: 3600)
    p.tone = .sky; let worn = p.wearing; p.pose()
    at = utc.date(from: DateComponents(year: 2027, month: 2, day: 1, hour: 3))!; check(p.newPostcard() == nil, true, "3 in the morning is still January"); _ = p.finish(worked: 1800)
    at += 2 * 3600; let c = p.newPostcard()
    check(c?.month, "2027-01", "January's card in February"); check(p.newPostcard() == nil, true, "only once"); check(c?.sessions, 4, "with the late one"); check(c?.hours, "2.3 hours", "hours"); check(c?.mostly, "Mostly at the courthouse", "where most of the time went"); check(c?.place, "Our camp", "no name yet")
    check([c?.title, c?.year], ["January", "2027"], "which month")
    p.tone = .coral; check(p.postcard("2027-01")?.wearing, worn, "Pip in what he had on then")
    let sees = [c?.title, c?.place, c?.hours, c?.mostly, c?.counted, c?.fileName].compactMap { $0 }.joined(separator: " "); check(sees.contains("secret") || sees.contains("Law"), false, "what the work was stays home")
    _ = p.finish(worked: 1500); check(p.postcard("2027-01")?.sessions, 4, "January stays as it was"); check(p.postcardNow?.sessions, 1, "this month so far"); check(p.postcardNow?.hours, "25 minutes", "less than an hour"); p.townNamed = "Pip Harbor"; check(p.postcardNow?.place, "Pip Harbor", "with the town's name")
    at = utc.date(from: DateComponents(year: 2027, month: 4, day: 2, hour: 9))!; check(p.newPostcard() == nil, true, "nothing was done in March, so no card"); at = utc.date(from: DateComponents(year: 2028, month: 1, day: 5, hour: 9))!; check(p.newPostcard() == nil, true, "nor in December")
    if let i = p.postcard("2027-01")?.picture() { check([i.width, i.height], [1600, 2000], "the picture is 1600 wide") } else { check(false, true, "a picture") }
    d.removePersistentDomain(forName: "local.simpletimer.tests.personal")
}
