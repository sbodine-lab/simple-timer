import AppKit

// See test.sh for what there is to run.

setvbuf(stdout, nil, _IONBF, 0)
var failures = 0, skipped = 0
func check<T: Equatable>(_ got: T, _ want: T, _ what: String) {
    if got != want { failures += 1; print("FAIL \(what): got \(got), want \(want)") }
}
/// While the Mac is locked no window gets the keyboard and nothing on the screen moves, so these cannot be checked then.
let locked = (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool ?? false
func checkAwake<T: Equatable>(_ got: T, _ want: T, _ what: String) { if locked { skipped += 1 } else { check(got, want, what) } }
func wait(_ s: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: s)) }
func result(_ what: String) {
    print(failures == 0 ? "All \(what) checks passed" : "\(failures) failed")
    if skipped > 0 { print("  \(skipped) skipped, because the Mac is locked") }
}

let suite = "local.simpletimer.tests.\(getpid())"
UserDefaults().removePersistentDomain(forName: suite)
let store = UserDefaults(suiteName: suite)!
Game.account = { "Alex Morgan" } // nobody's real name in a picture

// What macOS can be asked for, to see how it looks: SOLID=1 less transparency, FIRM=1 more contrast.
Touch.firmOverride = ProcessInfo.processInfo.environment["FIRM"].map { _ in true }

// Whether someone really is on a call right now is none of the checks' business.
Calls.pretend = false

switch CommandLine.arguments.dropFirst().first {
case "work": work()
case "cost": cost()
case "gallery": gallery(CommandLine.arguments[2])
case "sheets": sheets(CommandLine.arguments[2])
case "themes": themeList(CommandLine.arguments[2])
case "worlds": worlds(CommandLine.arguments[2], only: CommandLine.arguments.dropFirst(3).first)
case "ui": ui()
case "use": use()
case "feel": feel()
case "saved": saved(CommandLine.arguments[2], CommandLine.arguments[3])
case "hands": hands(CommandLine.arguments[2])
case "moves": moves(CommandLine.arguments[2])
case "sounds":
    let folder = URL(fileURLWithPath: CommandLine.arguments[2])
    for s in Sfx.allCases { for t in 0..<SoundBoard.takes(s) { try! SoundBoard.wav(SoundBoard.samples(s, take: t)).write(to: folder.appendingPathComponent("click-\(s)-\(t).wav")) } }
    for a in Alarm.allCases { try! SoundBoard.wav(SoundBoard.samples(a)).write(to: folder.appendingPathComponent("alarm-\(a).wav")) }
case "setup": setupPictures(CommandLine.arguments[2])
case "settings": settingsPictures(CommandLine.arguments[2])
case "paper": paperLive()
default: logic()
}
UserDefaults().removePersistentDomain(forName: suite)
exit(failures == 0 ? 0 : 1)
