import Cocoa
import AudioToolbox
import CoreAudio

// macOS exposes hardware brightness through DisplayServices on Apple silicon.
// Only bind the two symbols if present. Never dim the screen with a fake overlay.
final class Backlight {
    typealias Read = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    typealias Write = @convention(c) (UInt32, Float) -> Int32
    static let shared = Backlight()
    private var read: Read?
    private var write: Write?
    private init() {
        guard let framework = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let get = dlsym(framework, "DisplayServicesGetBrightness"),
              let set = dlsym(framework, "DisplayServicesSetBrightness") else { return }
        read = unsafeBitCast(get, to: Read.self)
        write = unsafeBitCast(set, to: Write.self)
    }
    func endpoint() -> Endpoint? {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard let read, let write, CGGetActiveDisplayList(16, &displays, &count) == .success,
              let id = displays.prefix(Int(count)).first(where: { CGDisplayIsBuiltin($0) == 1 }) else { return nil }
        var value: Float = 0
        guard read(id, &value) == 0, value.isFinite, (0...1).contains(value) else { return nil }
        return Endpoint(id: id, value: Double(value)) { write(id, Float($0)) == 0 }
    }
}

struct Endpoint {
    let id: UInt32
    let value: Double
    let set: (Double) -> Bool
    static func find(_ control: Control) -> Endpoint? {
        control == .volume ? sound() : Backlight.shared.endpoint()
    }
    private static func sound() -> Endpoint? {
        var size: UInt32 = 4
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
        var device: AudioDeviceID = 0
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &device) == noErr, device != 0 else { return nil }
        var mute = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute,
                                              mScope: kAudioDevicePropertyScopeOutput, mElement: 0)
        var muted: UInt32 = 0
        let silent = AudioObjectGetPropertyData(device, &mute, 0, nil, &size, &muted) == noErr && muted != 0
        for selector in [kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyVolumeScalar] {
            var volume = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: 0)
            var value: Float = 0
            var writable: DarwinBoolean = false
            guard AudioObjectIsPropertySettable(device, &volume, &writable) == noErr, writable.boolValue,
                  AudioObjectGetPropertyData(device, &volume, 0, nil, &size, &value) == noErr,
                  value.isFinite, (0...1).contains(value) else { continue }
            return Endpoint(id: device, value: silent ? 0 : Double(value)) { level in
                if silent && level == 0 { return true }
                var scalar = Float(level)
                guard AudioObjectSetPropertyData(device, &volume, 0, nil, 4, &scalar) == noErr else { return false }
                if silent {
                    var off: UInt32 = 0
                    return AudioObjectSetPropertyData(device, &mute, 0, nil, 4, &off) == noErr
                }
                return true
            }
        }
        return nil
    }
}

// Carry fractional movement between events, even when a device rounds its reported level.
struct LevelController {
    var lookup: (Control) -> Endpoint? = Endpoint.find
    private var previous: (control: Control, id: UInt32, level: Double, time: Double)?
    mutating func adjust(_ control: Control, by delta: Double, at time: Double) -> Double? {
        guard let device = lookup(control) else { previous = nil; return nil }
        var base = device.value
        if let last = previous, last.control == control, last.id == device.id, time-last.time < 0.25 {
            base = last.level
        }
        let level = control.level(base, adding: delta)
        guard device.set(level) else { previous = nil; return nil }
        previous = (control,device.id,level,time)
        return level
    }
}
