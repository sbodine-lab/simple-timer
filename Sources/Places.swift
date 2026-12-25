import AppKit

/// Which places people drift off to, and which parts of them are work.
///
/// Pip asks before stepping in, so a place on this list only ever costs you one "yes" a day. That is still one too many for
/// something most people have open for work, so Slack, Teams, Zoom, LinkedIn, mail, music and newspapers are not on it.
extension Focus {
    struct Place: Equatable { let id: String, name: String }
    /// Any of them can be switched off in Settings.
    struct Group { let name: String, sites: [String], apps: [String: String] }
    static let groups = [
        Group(name: "Social", sites: ["instagram.com", "tiktok.com", "x.com", "facebook.com", "threads.com", "snapchat.com", "pinterest.com", "tumblr.com", "bsky.app"], apps: [:]),
        Group(name: "Video", sites: ["youtube.com", "youtube.com/shorts", "netflix.com", "twitch.tv", "kick.com", "hulu.com", "disneyplus.com", "hbomax.com", "primevideo.com", "peacocktv.com", "paramountplus.com", "tv.apple.com", "crunchyroll.com", "tubitv.com", "pluto.tv", "rumble.com", "dailymotion.com"],
              apps: ["com.apple.TV": "Apple TV"]),
        Group(name: "Browsing", sites: ["reddit.com", "9gag.com", "imgur.com", "buzzfeed.com", "boredpanda.com", "tmz.com", "news.ycombinator.com", "fandom.com", "webtoons.com", "archiveofourown.org"], apps: [:]),
        Group(name: "Chat", sites: ["discord.com", "messenger.com", "web.whatsapp.com", "web.telegram.org", "messages.google.com", "character.ai"],
              apps: ["com.apple.MobileSMS": "Messages", "com.hnc.Discord": "Discord", "net.whatsapp.WhatsApp": "WhatsApp", "ru.keepcoder.Telegram": "Telegram",
                     "com.facebook.archon": "Messenger", "org.whispersystems.signal-desktop": "Signal", "com.tencent.xinWeChat": "WeChat"]),
        Group(name: "Games", sites: ["roblox.com", "chess.com", "lichess.org", "poki.com", "crazygames.com", "coolmathgames.com", "nytimes.com/games", "linkedin.com/games", "store.steampowered.com", "epicgames.com"],
              apps: ["com.valvesoftware.steam": "Steam", "com.epicgames.EpicGamesLauncher": "Epic Games", "com.roblox.RobloxPlayer": "Roblox", "com.mojang.minecraftlauncher": "Minecraft",
                     "com.apple.Chess": "Chess", "com.apple.games": "Games"]),
        Group(name: "Shopping", sites: ["amazon.com", "ebay.com", "etsy.com", "shein.com", "temu.com", "aliexpress.com", "target.com", "walmart.com", "bestbuy.com", "zara.com", "asos.com", "depop.com", "poshmark.com", "vinted.com", "stockx.com"], apps: [:]),
        Group(name: "News and sports", sites: ["espn.com", "sports.yahoo.com", "bleacherreport.com", "nba.com", "nfl.com", "mlb.com", "nhl.com", "nytimes.com/athletic", "draftkings.com", "fanduel.com", "prizepicks.com", "polymarket.com", "kalshi.com",
                                               "cnn.com", "foxnews.com", "dailymail.com", "nypost.com", "people.com"], apps: ["com.apple.news": "News"]),
    ]
    static let usualSites = Set(groups.flatMap(\.sites)), usualApps = Set(groups.flatMap(\.apps.keys))
    /// Usual places you switched off, and sites you added, by id. Kept by the app's settings.
    static var off: Set<String> = [], added: Set<String> = []

    static func often(_ id: String) -> Bool {
        if off.contains(id) { return false }
        if added.contains(id) { return true }
        if id.hasPrefix("site:") { return usualSites.contains(String(id.dropFirst(5))) }
        return usualApps.contains(id)
    }
    static func isUsual(_ id: String) -> Bool { id.hasPrefix("site:") ? usualSites.contains(String(id.dropFirst(5))) : usualApps.contains(id) }

    // MARK: One place, whatever it is called

    /// The same site under an older or another address.
    private static let moved = ["twitter.com": "x.com", "threads.net": "threads.com", "max.com": "hbomax.com", "play.max.com": "hbomax.com", "dailymail.co.uk": "dailymail.com", "discordapp.com": "discord.com", "youtu.be": "youtube.com", "redd.it": "reddit.com", "instagr.am": "instagram.com"]
    /// The app and the site are one place too. Saying yes to one is saying yes to both.
    private static let twins = ["com.hnc.Discord": "discord.com", "net.whatsapp.WhatsApp": "web.whatsapp.com", "ru.keepcoder.Telegram": "web.telegram.org", "com.facebook.archon": "messenger.com",
                                "com.apple.TV": "tv.apple.com", "com.valvesoftware.steam": "store.steampowered.com", "com.epicgames.EpicGamesLauncher": "epicgames.com", "com.roblox.RobloxPlayer": "roblox.com"]
    /// Every address a site goes by, for whoever has to find all of them.
    static func addresses(of site: String) -> [String] { let new = moved[site] ?? site; return [site] + ([new] + moved.filter { $0.value == new }.map(\.key).sorted()).filter { $0 != site } }
    /// What an earlier version wrote down, under the name it has now.
    static func renamed(_ id: String) -> String { id.hasPrefix("site:") ? "site:" + (moved[String(id.dropFirst(5))] ?? String(id.dropFirst(5))) : id }
    /// What was said about a place is kept under this.
    static func same(_ id: String) -> String {
        let id = whole(id)
        return twins[id].map { "site:" + $0 } ?? renamed(id)
    }

    // MARK: Websites

    /// "https://m.youtube.com/watch?v=1" is youtube.com. A usual place is known by its own name; anything else keeps its full one.
    /// `asTyped` keeps the address you typed when a site has several.
    static func host(_ address: String, asTyped: Bool = false) -> String? {
        guard let u = URLComponents(string: address), ["http", "https"].contains(u.scheme?.lowercased() ?? ""), var h = u.host?.lowercased(), !h.isEmpty else { return nil }
        if h.hasPrefix("www.") { h.removeFirst(4) }
        if asTyped, moved[h] != nil { return h }
        if let new = moved[h] { return new }
        if !asTyped, let shop = h.firstMatch(of: #/^(?:smile\.|m\.)?(amazon|ebay)\.(?:co\.|com\.)?[a-z]{2,3}$/#) { return shop.1 + ".com" } // amazon.co.uk and the others
        let sites = usualSites.union(added.filter { $0.hasPrefix("site:") }.map { String($0.dropFirst(5)) })
        if sites.contains(h) { return h }
        // The longest one that fits: a site you added can be a part of a usual one.
        guard let site = sites.filter({ h.hasSuffix("." + $0) }).max(by: { $0.count < $1.count }) else { return h }
        let part = h.dropLast(site.count + 1).split(separator: ".").map(String.init)
        return usualSites.contains(site) && part.contains(where: desks.contains) ? h : site
    }
    /// The parts of these sites that people go to for work: AWS is not shopping, and Ads Manager is not scrolling.
    private static let desks: Set<String> = ["ads", "adsmanager", "advertising", "business", "businessmanager", "marketing", "analytics", "developer", "developers", "dev", "docs", "api", "aws", "console", "dashboard", "create", "creator", "creators", "studio",
                                             "seller", "sellers", "sellercentral", "vendorcentral", "partner", "partners", "kdp", "read", "music", "support", "help", "careers", "jobs", "about", "corporate", "corp", "investor", "investors", "ir", "status", "engineering"]

    /// The place an address belongs to. A few pages are a place of their own: Shorts is not a lecture, and the crossword is not the news.
    static func place(at address: String) -> Place? {
        guard let h = host(address) else { return nil }
        let path = (URLComponents(string: address)?.path ?? "").lowercased()
        func under(_ starts: String...) -> Bool { starts.contains { path == $0 || path.hasPrefix($0 + "/") } }
        switch h {
        case "youtube.com" where under("/shorts"): return site("youtube.com/shorts")
        case "nytimes.com" where under("/games", "/crosswords", "/puzzles"): return site("nytimes.com/games")
        case "nytimes.com" where under("/athletic"): return site("nytimes.com/athletic")
        case "linkedin.com" where under("/games"): return site("linkedin.com/games")
        // One thread is where a search ends up, and often the answer. It is a place of its own until you start to scroll.
        case "reddit.com" where path.contains("/comments/"): return Place(id: "site:reddit.com" + answer, name: "Reddit")
        default: return site(h)
        }
    }
    /// The end of the id of a page that answers a question on a site that otherwise is a place to drift.
    static let answer = "#answer"
    /// The site such a page is on. What is said about one goes for all of it.
    static func whole(_ id: String) -> String { id.hasSuffix(answer) ? String(id.dropLast(answer.count)) : id }

    static func site(_ host: String) -> Place {
        let names = ["youtube.com": "YouTube", "youtube.com/shorts": "YouTube Shorts", "x.com": "X", "twitter.com": "X", "tiktok.com": "TikTok", "hbomax.com": "HBO Max", "max.com": "HBO Max", "espn.com": "ESPN", "disneyplus.com": "Disney+", "primevideo.com": "Prime Video", "twitch.tv": "Twitch",
                     "tv.apple.com": "Apple TV", "tubitv.com": "Tubi", "pluto.tv": "Pluto TV",
                     "web.whatsapp.com": "WhatsApp", "web.telegram.org": "Telegram", "messages.google.com": "Google Messages", "character.ai": "Character.AI", "news.ycombinator.com": "Hacker News", "archiveofourown.org": "AO3", "webtoons.com": "Webtoon",
                     "store.steampowered.com": "Steam", "crazygames.com": "CrazyGames", "nytimes.com/games": "NYT Games", "nytimes.com/athletic": "The Athletic", "linkedin.com/games": "LinkedIn Games",
                     "dailymail.co.uk": "Daily Mail", "dailymail.com": "Daily Mail", "nypost.com": "New York Post", "sports.yahoo.com": "Yahoo Sports", "bleacherreport.com": "Bleacher Report", "draftkings.com": "DraftKings", "fanduel.com": "FanDuel", "prizepicks.com": "PrizePicks",
                     "boredpanda.com": "Bored Panda", "foxnews.com": "Fox News", "cnn.com": "CNN", "nba.com": "NBA", "nfl.com": "NFL", "mlb.com": "MLB", "nhl.com": "NHL", "bsky.app": "Bluesky", "9gag.com": "9GAG", "tmz.com": "TMZ", "coolmathgames.com": "Coolmath Games", "epicgames.com": "Epic Games",
                     "peacocktv.com": "Peacock", "paramountplus.com": "Paramount+", "bereal.com": "BeReal", "buzzfeed.com": "BuzzFeed", "ebay.com": "eBay", "aliexpress.com": "AliExpress", "bestbuy.com": "Best Buy", "asos.com": "ASOS", "stockx.com": "StockX", "lichess.org": "Lichess", "threads.net": "Threads", "threads.com": "Threads", "kick.com": "Kick", "crunchyroll.com": "Crunchyroll", "shein.com": "SHEIN"]
        let short = host.split(separator: ".").first.map(String.init) ?? host
        return Place(id: "site:" + host, name: names[host] ?? (usualSites.contains(host) ? short.prefix(1).uppercased() + short.dropFirst() : host))
    }
    /// "Reddit.com/r/x" or "https://www.etsy.com" is etsy.com.
    static func cleanSite(_ typed: String) -> String? {
        var t = typed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !t.contains("://") { t = "https://" + t }
        guard var h = URLComponents(string: t)?.host, h.contains("."), h.count > 3 else { return nil }
        if h.hasPrefix("www.") { h.removeFirst(4) }
        return moved[h] ?? h
    }

    // MARK: Apps

    /// Apps say what they are for. Games and social apps are rarely work, but these are.
    private static let busy: Set<String> = ["com.apple.FaceTime", "com.apple.PhotoBooth", "com.apple.GenerativePlaygroundApp", "com.apple.freeform", "com.Roblox.RobloxStudio", "com.tinyspeck.slackmacgap", "com.microsoft.teams", "com.microsoft.teams2", "us.zoom.xos", "com.linkedin.LinkedIn"]
    static func offDuty(_ id: String, kind: String) -> Bool {
        if often(id) { return true }
        if off.contains(id) || busy.contains(id) { return false }
        return kind.hasSuffix("games") || kind.hasSuffix("social-networking") || kind.hasSuffix("entertainment")
    }
    static func offDuty(_ app: NSRunningApplication) -> Bool {
        app.bundleIdentifier.map { offDuty($0, kind: app.bundleURL.flatMap(Bundle.init(url:))?.infoDictionary?["LSApplicationCategoryType"] as? String ?? "") } ?? false
    }
    /// A website installed as an app from Chrome.
    static func website(of app: NSRunningApplication) -> String? {
        guard app.bundleIdentifier?.contains(".app.") == true, let info = app.bundleURL.flatMap(Bundle.init(url:))?.infoDictionary else { return nil }
        return info["CrAppModeShortcutURL"] as? String
    }
}
