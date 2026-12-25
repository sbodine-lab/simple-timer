import Foundation

/// A kind of work: the building it puts up and the words that give it away. The one table for both directions:
/// a new name gets a fitting building ("LSAT" the courthouse), and what you type finds the kind of work it is for ("45 min homework").
struct Kind {
    let name: String, icon: String
    /// A wide net, like school or work. Something closer always wins: "law school" is law.
    var broad = false
    /// These mean it wherever they stand: "homework".
    let sure: Set<String>
    /// Everyday words. They count in a name, or when nothing else was typed: "30 run", but not "run the numbers".
    let maybe: Set<String>
    /// Another building, for when someone else on the page has this one.
    var other: String?

    private init(_ name: String, _ icon: String, broad: Bool = false, or other: String? = nil, _ sure: String, maybe: String = "") {
        self.name = name; self.icon = icon; self.broad = broad; self.other = other
        func list(_ s: String) -> Set<String> { Set(s.split(whereSeparator: { $0 == "," || $0 == "\n" }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }) }
        self.sure = list(sure); self.maybe = list(maybe)
    }

    static let all = [
        Kind("Classes", "school", broad: true, """
            school, class, classes, homework, hw, coursework, lecture, lectures, recitation, seminar, exam, exams, midterm, midterms, finals, quiz, quizzes, pset, psets, problem set, problem sets,
            practice problems, practice test, practice exam, assignment, assignments, semester, college, university, study, studying, study guide, study group, flashcards, anki, textbook, syllabus, book report, group project,
            math, maths, mathematics, calculus, calc, algebra, precalc, geometry, trigonometry, trig, statistics, geography, econ, economics, microeconomics, macroeconomics, philosophy, psychology, psych, sociology, anthropology,
            political science, poli sci, social studies, english, gre, gmat, ged, gcse, gcses, a levels, college apps, college applications, school applications, scholarship, scholarships, extra credit, summer school, night school,
            physics, chemistry, chem, orgo, ochem, biochem, biology, astronomy, geology, lab report, lab reports, essay, essays, thesis, term paper, lsat, mcat, anatomy, physiology, spanish, french, german, latin, grading, tutoring, office hours, test prep
            """, maybe: "course, courses, final, test, tests, practice, notes, chapter, chapters, review, revise, revision, history, stats, sat, sats, act, ap, campus, uni, student, exercises, problems, science, bio, learning, learn, module, modules, tutorial, tutorials, degree"),
        Kind("Work", "tower", broad: true, """
            office, meeting, meetings, standup, inbox, client, clients, consulting, okrs, kpis, day job, home office, performance review, performance reviews, one on one, one on ones, status report, quarterly report, weekly report, project management, product management
            """, maybe: """
            work, job, email, emails, slides, deck, decks, presentation, presentations, report, reports, memo, memos, admin, boss, manager, shift, operations, ops, hr, logistics, corporate, calls, call, planning, weekly review, strategy, spreadsheet, spreadsheets, reporting
            """),
        Kind("Job search", "hall", or: "lighthouse", """
            job search, job hunt, job hunting, recruiting, recruitment, job application, job applications, internship, internships, internship search, applying, resume, resumes, cv, cover letter, cover letters,
            interview, interviews, interviewing, interview prep, mock interview, mock interviews, case interview, case interviews, case prep, networking, technicals, linkedin, superday, superdays,
            cold email, cold emails, cold emailing, coffee chat, coffee chats, hirevue, career fair, career change
            """, maybe: "ib, application, applications, career, careers, jobs, offer, offers, hiring, banking"),
        Kind("Business", "shop", """
            business, startup, startups, marketing, sales, ecommerce, etsy, shopify, freelance, freelancing, entrepreneurship, small business, social media, seo, fundraising, pitch deck, pitch decks, business plan,
            customers, customer service, customer support, inventory, product launch, mba, business school, side business, dropshipping, market research, case study, case studies, instagram page
            """, maybe: "store, shop, product, products, pitch, launch, orders, company, brand, ads, leads, retail, growth, content, shipping, customer, market, commerce, supply chain"),
        Kind("Side project", "cabin", broad: true, "side project, side projects, side hustle, side gig, passion project, hobby, hobbies", maybe: "project, projects, idea, ideas, tinkering, experiment, experiments, side"),
        Kind("Coding", "lab", """
            coding, code, programming, leetcode, hackerrank, software, software engineering, software development, developer, web dev, web development, app development, app dev, ios, android, python, javascript, typescript, java, sql, html, css, c++, c#,
            github, data science, data analysis, data engineering, data structures, machine learning, deep learning, algorithms, pull request, pull requests, debugging, debug, backend, frontend, full stack, devops, cybersecurity, cyber security,
            comp sci, computer science, hackathon, coding bootcamp, game dev, game development, game design, unit tests, refactor, refactoring, system design, system architecture, docker, kubernetes, open source, side app, information technology
            """, maybe: "dev, app, apps, website, site, bug, bugs, api, deploy, cs, ai, ml, data, react, rust, swift, tech, computer, computers, scripts, hacking, program, server, servers"),
        Kind("Writing", "lighthouse", """
            writing, essay, essays, novel, novels, blog, blogging, blog post, blog posts, manuscript, screenplay, screenwriting, poetry, poem, poems, journalism, copywriting, short story, short stories, fiction, nonfiction, memoir, nanowrimo,
            newsletter, personal statement, op ed, creative writing, substack, ghostwriting, book proposal, book draft, speechwriting, technical writing, dissertation writing
            """, maybe: "write, draft, drafts, drafting, story, stories, journal, journaling, article, articles, script, edit, edits, editing, copy, outline, words, author, wip"),
        Kind("Reading", "library", or: "cabin", "reading, book club, kindle, audiobook, audiobooks, goodreads, reading list, ebook, ebooks", maybe: "read, book, books, novel, articles, papers, literature, lit, magazine, magazines"),
        Kind("Design", "castle", """
            design, designing, graphic design, web design, ui design, ux design, product design, interior design, ux, ui, figma, illustration, illustrating, drawing, painting, sketching, art, art history, photography, photoshop, animation, animating,
            architecture, fashion, fashion design, typography, creative, calligraphy, watercolor, watercolour, logo, logos, branding, 3d modeling, procreate, comics, digital art, photo editing, storyboard, storyboards
            """, maybe: "draw, paint, sketch, sketches, photo, photos, artwork, mockup, mockups, wireframe, wireframes, poster, posters, portfolio, designs, comic, gallery, creativity, visual, visuals"),
        Kind("Music", "studio", """
            music, guitar, piano, violin, viola, cello, drums, drumming, bass guitar, saxophone, sax, trumpet, clarinet, flute, trombone, ukulele, banjo, harp, singing, vocals, songwriting, choir, orchestra, marching band, music theory, ear training,
            ableton, garageband, music production, dj, djing, recital, band practice, composing, jazz, karaoke, podcast, podcasting, voiceover, video editing, youtube, tiktok, vlog, vlogging, film editing
            """, maybe: "practice, song, songs, sing, band, bass, scales, beats, mixing, chords, album, instrument, recording, voice, organ, concert, streaming, video, videos"),
        Kind("Fitness", "gym", """
            fitness, workout, workouts, work out, working out, gym, jogging, yoga, pilates, weightlifting, cardio, crossfit, bodybuilding, powerlifting, marathon, half marathon, marathon training, triathlon, treadmill, hiit, strength training,
            stretching, spin class, personal training, calisthenics, pushups, push ups, pullups, pull ups, situps, peloton, climbing, bouldering, leg day, rehab exercises
            """, maybe: "run, running, jog, exercise, exercising, lift, lifting, weights, stretch, health, wellness, training, hike, hiking, walk, walking, bike, biking, cycling, swim, legs, abs, steps, sweat"),
        Kind("Home", "home", broad: true, """
            chores, laundry, cleaning, housework, errands, groceries, grocery shopping, tidying, declutter, decluttering, dishes, house hunting, apartment hunting, wedding, wedding planning, parenting, childcare, self care, vacuuming, life admin, family time,
            genealogy, housekeeping, ironing, home stuff
            """, maybe: """
            home, house, clean, tidy, personal, personal stuff, life, kids, baby, dog, cat, pets, family, packing, moving, shopping, me time, me, household, apartment, admin, hobby, hobbies,
            workout, gym, yoga, run, running, exercise, walk, stretching, guitar, piano, music, cooking, baking, gardening, knitting, crochet, meditation, journaling, painting, drawing, budget, taxes, bills, life
            """),
        Kind("Research", "library", or: "lab", """
            research, thesis, dissertation, phd, lit review, literature review, research paper, research papers, journal article, journal articles, grant, grants, grant proposal, grant writing, fieldwork, term paper, capstone, postdoc, archives, peer review,
            citations, bibliography, zotero, academia, thesis writing, dissertation writing, field notes, legal research
            """, maybe: "paper, papers, proposal, sources, academic, abstract, survey, surveys, data, conference, findings"),
        Kind("Law", "courthouse", """
            law, legal, lsat, bar exam, bar prep, law school, law review, lawsuit, litigation, contracts, contract review, attorney, lawyer, paralegal, moot court, mock trial, torts, deposition, depositions, compliance, legislation, constitutional law, con law,
            case law, case brief, case briefs, court case, court cases, billable, billables, billable hours, patent, patents, prelaw, criminal justice, criminology, legal research, legal writing, estate planning
            """, maybe: "contract, court, trial, case, cases, brief, briefs, motion, motions, justice, bar, rights, evidence, trademark"),
        Kind("Medicine", "hospital", """
            medicine, medical, mcat, usmle, anatomy, physiology, pharmacology, pharmacy, nursing, nursing school, nclex, nurse, med school, medical school, premed, patients, patient notes, clinical, clinicals, clinic, residency, surgery, cardiology, pathology,
            radiology, dentistry, dental, dental school, veterinary, vet school, physical therapy, occupational therapy, speech therapy, hospital, healthcare, health care, emt, public health, epidemiology, immunology, microbiology, step 1, step 2, charting, psychiatry, pediatrics
            """, maybe: "doctor, charts, rounds, patient, vet, health, therapy, ward, caregiving, wards, med, meds"),
        Kind("Teaching", "school", or: "hall", """
            teaching, lesson plan, lesson plans, lesson planning, grading, tutoring, curriculum, office hours, teacher, homeschool, homeschooling, mentoring, classroom, report cards, preschool, kindergarten, student papers, student essays
            """, maybe: "lesson, lessons, grade, grades, students, mentor, marking, teach, tutor, workshops"),
        Kind("Languages", "balloon", """
            language, languages, spanish, french, german, italian, portuguese, mandarin, chinese, cantonese, japanese, korean, arabic, hebrew, hindi, urdu, russian, ukrainian, turkish, greek, latin, dutch, swedish, norwegian, danish, finnish, czech, hungarian,
            vietnamese, indonesian, tagalog, swahili, persian, farsi, welsh, duolingo, toefl, ielts, esl, kanji, jlpt, vocab, vocabulary, sign language, asl, translation, translating, language learning, linguistics, trip planning, travel planning
            """, maybe: "polish, thai, irish, english, travel, trip, trips, vacation, grammar, itinerary, phrases, conversation, visa, abroad, holiday"),
        Kind("Money", "bank", """
            money, finance, finances, personal finance, budget, budgeting, taxes, tax return, bookkeeping, accounting, accountant, invoices, invoicing, payroll, investment banking, ibanking, ib recruiting, banking, private equity, hedge fund, venture capital, investing,
            investments, stock market, real estate, mortgage, cfa, cpa, financial model, financial modeling, lbo, dcf, valuation, m&a, insurance, actuarial, audit, expense report, expense reports, economics club, finance club
            """, maybe: "ib, tax, bank, bills, bill, expenses, trading, stocks, crypto, savings, loan, loans, rent, invoice, credit, retirement, pension"),
        Kind("Making", "workshop", """
            woodworking, carpentry, pottery, ceramics, sewing, knitting, crochet, crocheting, quilting, embroidery, diy, crafts, crafting, leatherwork, 3d printing, robotics, electronics, soldering, arduino, raspberry pi, engineering, mechanical engineering,
            electrical engineering, civil engineering, home improvement, home repair, home repairs, renovation, renovating, remodeling, car repair, jewelry, jewellery, model kits, model building, metalwork, welding, blacksmithing, origami, scrapbooking, prototyping, cad,
            solidworks, autocad, construction, plumbing, furniture, lego, machining, sculpture, sculpting, upholstery
            """, maybe: "making, maker, make, build, building, repair, repairs, fix, fixing, wood, tools, craft, prototype, prototypes, sew, knit, models, garage, manufacturing, assembly, handmade, car"),
        Kind("Cooking", "cafe", """
            cooking, baking, recipe, recipes, meal prep, meal planning, barista, pastry, sourdough, restaurant, catering, kitchen, culinary, culinary school, latte art, food blog, bartending, barbecue, brewing, cake decorating
            """, maybe: "cook, bake, food, meal, meals, dinner, lunch, breakfast, coffee, cafe, bread, cake, menu, wine, tea, chef, bakery"),
        Kind("Garden", "greenhouse", """
            garden, gardening, plants, houseplants, botany, landscaping, farm, farming, greenhouse, permaculture, horticulture, lawn, yard work, yardwork, composting, seedlings, environmental science, sustainability, ecology, conservation, beekeeping, floristry, forestry, bonsai,
            agriculture, community garden, bird watching
            """, maybe: "plant, seeds, yard, soil, trees, flowers, outdoors, nature, climate, environment, weeding, watering"),
        Kind("Performing", "theater", """
            performing, acting, theater, theatre, drama, dance, dancing, ballet, rehearsal, rehearsals, rehearse, rehearsing, audition, auditions, improv, standup comedy, stand up comedy, comedy, magic tricks, musical theater, choreography, opera, filmmaking, short film,
            directing, public speaking, speech and debate, toastmasters, monologue, monologues, learn lines, learning lines, cosplay, circus, school play, cinema, dance class
            """, maybe: "film, play, lines, stage, show, scene, scenes, speech, speeches, movie, movies, performance, debate, magic"),
        Kind("Sports", "stadium", """
            sports, soccer, football, basketball, baseball, softball, volleyball, tennis, hockey, lacrosse, rugby, cricket, golf, golfing, badminton, pickleball, swimming, swim team, swim practice, track and field, cross country, rowing, wrestling, boxing, martial arts, karate,
            judo, jiu jitsu, bjj, taekwondo, fencing, gymnastics, skiing, snowboarding, skateboarding, surfing, ping pong, table tennis, ultimate frisbee, esports, fantasy football, horse riding, ice skating
            """, maybe: "sport, match, league, athletics, track, crew, coach, coaching, team practice, tournament"),
        // Never offered, but there for whoever types them.
        Kind("Science", "lab", """
            physics, chemistry, chem, orgo, ochem, organic chemistry, biochem, biochemistry, biology, astronomy, astrophysics, geology, neuroscience, genetics, lab report, lab reports, lab work, thermodynamics, quantum, quantum mechanics, meteorology, stargazing
            """, maybe: "bio, lab, science, sciences, space, telescope, experiment, experiments, stars"),
        Kind("Community", "hall", broad: true, """
            volunteering, volunteer, nonprofit, charity, politics, city council, student government, student council, fraternity, sorority, greek life, church, bible study, bible, scripture, quran, torah, ministry, sunday school, prayer, activism, advocacy, model un, mun,
            case club, case comp, case competition, consulting club, scouts, board meeting, government, public policy, civics, diplomacy, event planning, hoa, pta
            """, maybe: "club, clubs, council, committee, board, community, society, association, org, policy, service, event, events, group, team, organization, campaign, leadership, union, faith"),
        Kind("Games", "castle", "chess, dnd, d&d, dungeons and dragons, board games, board game, gaming, video games, worldbuilding, tabletop, warhammer, sudoku, crosswords, crossword", maybe: "game, games, puzzle, puzzles"),
        Kind("Calm", "lighthouse", "meditation, meditating, mindfulness, breathing exercises, gratitude journal", maybe: "calm, rest, peace, therapy, quiet"),
    ]

    // MARK: Offered in the welcome

    /// The most common dozen, and then the rest.
    static let common = ["Classes", "Work", "Job search", "Business", "Side project", "Coding", "Writing", "Reading", "Design", "Music", "Fitness", "Home"]
    static let more = ["Research", "Law", "Medicine", "Teaching", "Languages", "Money", "Making", "Cooking", "Garden", "Performing", "Sports"]
    /// Everything on offer. Two that share a building never stand next to each other looking the same: the one not taken yet gets its other one.
    static func offered(besides taken: [Label] = []) -> [Label] {
        (common + more).compactMap { n in all.first { $0.name == n } }.map { k in
            if let l = taken.first(where: { $0.name == k.name }) { return l }
            let free = [k.icon, k.other].compactMap { $0 }.first { i in !taken.contains { $0.icon == i } }
            return Label(name: k.name, icon: free ?? k.icon)
        }
    }

    // MARK: Finding words

    /// Words that say nothing about what it is.
    private static let filler: Set<String> = ["for", "on", "the", "a", "an", "my", "our", "some", "of", "and", "to", "in", "with", "do", "doing", "time", "session", "sessions", "stuff", "things", "prep", "preparation", "block", "sprint",
        "please", "bit", "quick", "little", "focus", "get", "let's", "lets", "go", "start", "now", "today", "tonight", "just", "new", "other", "main", "general", "misc", "&", "-", "+", "daily", "weekly", "extra"]
    /// Days and such are in names, and in everything else too.
    private static let everyday: Set<String> = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "morning", "evening", "night", "week", "month", "year", "big", "small", "first", "last", "next", "old", "good", "best", "better", "daily", "plan", "plans", "list", "task", "tasks", "todo", "catch", "up", "off", "out", "deep", "fun", "free"]
    /// Said in passing: these have nothing to do with the word in them.
    private static let passing: Set<String> = ["work on", "working on", "of course", "state of the art", "work through", "working through", "class action", "in class", "code of conduct", "law of", "personal best", "market street"]

    struct Hit { let kind: Int, sure: Bool, words: Range<Int>
        /// How much it says: something close beats something broad, and two words together beat one.
        var weight: Int { (sure ? 10 : 4) + (Kind.all[kind].broad ? 0 : 3) + (words.count - 1) * 2 }
    }
    private static let book: [String: [(kind: Int, sure: Bool)]] = {
        var b: [String: [(Int, Bool)]] = [:]
        for (i, k) in all.enumerated() {
            for w in k.sure { b[w, default: []].append((i, true)) }
            for w in k.maybe where !k.sure.contains(w) { b[w, default: []].append((i, false)) }
        }
        return b
    }()

    /// Small letters, no accents, nothing hanging on: "Résumé," is "resume".
    static func plain(_ w: some StringProtocol) -> String {
        var s = w.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US")).lowercased().replacingOccurrences(of: "’", with: "'")
        while let c = s.first, "#,.!?()\"“”:;'*".contains(c) { s.removeFirst() }
        while let c = s.last, ",.!?()\"“”:;'*".contains(c) { s.removeLast() }
        if s.hasSuffix("'s") { s.removeLast(2) }
        let whole = s.replacingOccurrences(of: "-", with: "")
        return whole.count > 1 && book[whole] != nil ? whole : s
    }
    private static func look(_ s: String) -> [(kind: Int, sure: Bool)] { book[s] ?? (s.count > 3 && s.hasSuffix("s") && !s.hasSuffix("ss") ? book[String(s.dropLast())] : nil) ?? [] }

    /// Everything these words could be about. The longest words together come first, and nothing inside them counts again.
    static func hits(_ words: [String]) -> [Hit] {
        var all: [Hit] = [], i = 0
        while i < words.count {
            var step = 1
            for n in stride(from: min(4, words.count - i), through: 1, by: -1) {
                let s = words[i..<i + n].joined(separator: " ")
                if n > 1, passing.contains(s) { step = n; break }
                let found = n == 1 && filler.contains(s) ? [] : look(s)
                if !found.isEmpty { all += found.map { Hit(kind: $0.kind, sure: $0.sure, words: i..<i + n) }; step = n; break }
            }
            i += step
        }
        return all
    }
    private static func split(_ name: String) -> [String] {
        name.split(whereSeparator: { $0.isWhitespace || $0 == "/" || $0 == "," }).flatMap { w -> [String] in
            let s = plain(w)
            return s.contains("-") ? s.split(separator: "-").map(String.init) : [s]
        }.filter { !$0.isEmpty }
    }

    /// The building that fits a name, or nothing if the name says nothing. Of two that fit as well, the later word is the thing itself: "medical writing" is writing.
    static func building(for name: String) -> String? {
        if name.trimmingCharacters(in: .whitespaces) == "IT" { return "lab" } // the one that is only a word in small letters
        return best(split(name)).map { all[$0.kind].icon }
    }
    private static func best(_ words: [String]) -> Hit? {
        var top: Hit?
        for h in hits(words) where top.map({ h.weight > $0.weight || h.weight == $0.weight && h.words.lowerBound > $0.words.lowerBound }) ?? true { top = h }
        return top
    }

    /// What a kind of work someone named is about: every sure word in it, or else the best guess.
    private static func kinds(of name: String) -> Set<Int> {
        if let k = known[name] { return k }
        let words = split(name), sure = Set(hits(words).filter(\.sure).map(\.kind) + words.flatMap { w in look(w).filter(\.sure).map(\.kind) })
        let k = sure.isEmpty ? Set(hits(words).map(\.kind)) : sure
        if known.count > 60 { known = [:] }
        known[name] = k
        return k
    }
    private static var known: [String: Set<Int>] = [:]

    // MARK: Reading what was typed

    /// Which of these someone means, and the words that say so. `isTime` knows "min" and "five", which never name anything.
    /// A name typed out comes first. Then the one that is on now, if it fits at all, and then whatever fits best.
    static func find(_ typed: [String], in labels: [Label], now: Label, isTime: (String) -> Bool) -> (label: Label, words: Range<Int>)? {
        let words = typed.map(plain), found = hits(words)
        var top: (label: Label, words: Range<Int>, score: Int)?
        for l in labels {
            var mine: (Range<Int>, Int)?
            func say(_ r: Range<Int>, _ score: Int) { if score > mine?.1 ?? 0 { mine = (r, score) } }
            let name = split(l.name)
            guard !name.isEmpty else { continue }
            let about = kinds(of: l.name), told = Set(found.filter { about.contains($0.kind) }.flatMap(\.words))
            /// Nothing was typed but the time and what it is for.
            let only = words.indices.allSatisfy { i in told.contains(i) || words[i].isEmpty || filler.contains(words[i]) || name.contains(words[i]) || !sentence.contains(words[i]) && isTime(words[i]) }
            // Its whole name.
            if !name.allSatisfy(isTime) {
                for i in words.indices where i + name.count <= words.count && Array(words[i..<i + name.count]) == name {
                    let r = i..<i + name.count
                    if typed[i].hasPrefix("#") { say(r, 1000) }
                    else if name.count > 1 || !common(name[0]) { say(r, 100 + name.count) }
                    else if only || stands(r, words, isTime) { say(r, 90) }
                }
            }
            // One word of it. "Atlas" is enough for "Atlas website", "website" is not.
            if name.count > 1 { for w in name where w.count > 1 && !filler.contains(w) && !isTime(w) {
                guard let i = words.firstIndex(of: w) else { continue }
                if !common(w) { say(i..<i + 1, 50) } else if only { say(i..<i + 1, 20) }
            } }
            // Or what it is about.
            for h in found where about.contains(h.kind) && (h.sure || only) { say(h.words, h.weight + (l == now ? 20 : 0)) }
            if let m = mine, m.1 > top?.score ?? 0 || m.1 == top?.score && l == now { top = (l, m.0, m.1) }
        }
        return top.map { ($0.label, $0.words) }
    }
    /// With one of these it is something to do, and not just a kind of work.
    private static let sentence: Set<String> = ["it", "this", "that", "them", "him", "her", "me", "you", "what", "how", "break", "down", "up", "into", "even"]
    /// A word that turns up in all kinds of sentences.
    private static func common(_ w: String) -> Bool {
        if filler.contains(w) || everyday.contains(w) { return true }
        let l = look(w)
        return !l.isEmpty && !l.contains { $0.sure }
    }
    /// First or last, like a tag, and not the start of a sentence: "25 work call Dan", but not "25 work on the call".
    private static func stands(_ r: Range<Int>, _ words: [String], _ isTime: (String) -> Bool) -> Bool {
        func time(_ w: String) -> Bool { !sentence.contains(w) && !filler.contains(w) && isTime(w) }
        let rest = words.indices.filter { !filler.contains(words[$0]) && !time(words[$0]) }
        if rest.last == r.upperBound - 1 { return r.upperBound == words.count || time(words[r.upperBound]) }
        guard rest.first == r.lowerBound, r.upperBound < words.count else { return false }
        return !["on", "the", "a", "an", "my", "our", "this", "that", "these", "through", "up", "out", "with", "to", "in", "at", "over", "about"].contains(words[r.upperBound])
    }

    /// Whether these words only say what kind of time it is ("school homework") and nothing to finish ("outline essay").
    static func only(_ typed: [String], name l: Label) -> Bool {
        let words = typed.map(plain), about = kinds(of: l.name), told = Set(hits(words).filter { about.contains($0.kind) }.flatMap(\.words)), name = split(l.name)
        return words.indices.allSatisfy { told.contains($0) || filler.contains(words[$0]) || name.contains(words[$0]) }
    }
}

extension Game {
    enum Purpose: Equatable { case label(Label), rest }

    /// Finds a kind of work in what was typed: "45 min school", "25 for homework", "10 min break".
    func purpose(in text: String) -> (Purpose, rest: String)? {
        var words = text.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        if words.count > 40 { words = Array(words.prefix(20) + words.suffix(20)) } // as in splitAim
        func means(_ w: String) -> Bool { isTime(w) || isTime("5 " + w) }
        let open = words.count > 1 && (words.last == "open" || words[0] == "open") // "school open" and "open emails" count up
        var found: Purpose?
        // "Break down the case" is work.
        if let i = words.firstIndex(where: { Kind.plain($0) == "break" }), i + 1 == words.count || !["down", "even", "into", "up", "out", "apart", "through"].contains(Kind.plain(words[i + 1])) {
            found = .rest
            words.removeAll { Kind.plain($0) == "break" }
        } else if let (l, range) = Kind.find(words, in: labels, now: label, isTime: { means($0) || $0 == "open" && open }) {
            words.removeSubrange(range)
            found = .label(l)
        }
        guard let found else { return nil }
        words = words.map { $0.hasSuffix(":") ? String($0.dropLast()) : $0 }.filter { $0.contains { $0.isLetter || $0.isNumber } } // "25: school", "school - 25"
        words.removeAll { w in w.allSatisfy(\.isLetter) && !means(w) && !["until", "till", "til", "by", "at", "noon", "midnight", "past", "am", "pm", "more", "add", "plus"].contains(w) }
        if words.allSatisfy({ w in w.allSatisfy(\.isLetter) && !isTime(w) }) { words = [] }
        return (found, words.joined(separator: " "))
    }
}
