import CoreAudio
import CoreMediaIO

/// Whether you are on a call: a microphone or camera in use by any app. Asking needs no permission and hears nothing.
///
/// The first question takes a third of a second, because the Mac loads its cameras for it, and the ones after that a
/// quarter of a millisecond. So it is asked away from the main thread and the answer is kept for a moment.
final class Calls {
    static let shared = Calls()
    /// Tests say so themselves.
    static var pretend: Bool?
    /// Nil until the Mac has answered. Whoever takes the pointer waits for that.
    static var known: Bool? { pretend ?? shared.known }

    private let ask: () -> Bool, now: () -> Double, away: (@escaping () -> Void) -> Void, back: (@escaping () -> Void) -> Void
    private var answer: Bool?, at = 0.0, rest = 1.0, asking = false
    private static let queue = DispatchQueue(label: "calls", qos: .utility)
    /// An answer older than this is not one.
    static let good = 6.0

    init(ask: @escaping () -> Bool = { Calls.microphone || Calls.camera }, now: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime },
         away: @escaping (@escaping () -> Void) -> Void = { Calls.queue.async(execute: $0) }, back: @escaping (@escaping () -> Void) -> Void = { DispatchQueue.main.async(execute: $0) }) {
        self.ask = ask; self.now = now; self.away = away; self.back = back
    }

    var known: Bool? {
        if !asking, answer == nil || now() - at >= rest { renew() }
        return now() - at < Self.good ? answer : nil
    }
    private func renew() {
        asking = true
        away { [weak self] in
            guard let self else { return }
            let from = now(), on = ask(), cost = now() - from
            back { [weak self] in
                guard let self else { return }
                asking = false; answer = on; at = now()
                rest = min(max(1, cost * 100), Self.good - 2) // never more than a hundredth of the time
            }
        }
    }

    // MARK: Microphones

    /// A device as it is right now. A headset on a cable is often one device for both ways, and playing music through it is not a call.
    struct Ear: Equatable { var runs: Bool, hears: Bool, plays: Bool }
    /// `recording` is the slow question, whether any app is really listening. It is asked only when a device that does both is in use.
    static func listening(_ ears: [Ear], recording: () -> Bool?) -> Bool {
        let used = ears.filter { $0.runs && $0.hears }
        if used.contains(where: { !$0.plays }) { return true }
        return !used.isEmpty && recording() ?? true
    }

    private static func devices(_ system: AudioObjectID, _ selector: AudioObjectPropertySelector) -> [AudioObjectID] {
        var a = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == 0, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == 0 else { return [] }
        return ids
    }
    private static func yes(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> Bool? {
        var a = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain), on: UInt32 = 0, size: UInt32 = 4
        return AudioObjectGetPropertyData(id, &a, 0, nil, &size, &on) == 0 ? on != 0 : nil
    }
    private static var microphone: Bool {
        let system = AudioObjectID(kAudioObjectSystemObject)
        let ears = devices(system, kAudioHardwarePropertyDevices).map { d in
            func has(_ scope: AudioObjectPropertyScope) -> Bool {
                var a = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: scope, mElement: kAudioObjectPropertyElementMain), size: UInt32 = 0
                return AudioObjectGetPropertyDataSize(d, &a, 0, nil, &size) == 0 && size > 0
            }
            return Ear(runs: yes(d, kAudioDevicePropertyDeviceIsRunningSomewhere) ?? false, hears: has(kAudioDevicePropertyScopeInput), plays: has(kAudioDevicePropertyScopeOutput))
        }
        return listening(ears) {
            guard #available(macOS 14.2, *) else { return nil }
            let apps = devices(system, kAudioHardwarePropertyProcessObjectList)
            return apps.isEmpty ? nil : apps.contains { yes($0, kAudioProcessPropertyIsRunningInput) ?? false }
        }
    }
    private static var camera: Bool {
        var a = CMIOObjectPropertyAddress(mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices), mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal), mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
        var size: UInt32 = 0, used: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(CMIOObjectID(kCMIOObjectSystemObject), &a, 0, nil, &size) == 0, size > 0 else { return false }
        var ids = [CMIOObjectID](repeating: 0, count: Int(size) / MemoryLayout<CMIOObjectID>.size)
        guard CMIOObjectGetPropertyData(CMIOObjectID(kCMIOObjectSystemObject), &a, 0, nil, size, &used, &ids) == 0 else { return false }
        return ids.contains { d in
            var r = CMIOObjectPropertyAddress(mSelector: CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere), mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeWildcard), mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementWildcard))
            var on: UInt32 = 0, got: UInt32 = 0
            return CMIOObjectGetPropertyData(d, &r, 0, nil, 4, &got, &on) == 0 && on != 0
        }
    }
}
