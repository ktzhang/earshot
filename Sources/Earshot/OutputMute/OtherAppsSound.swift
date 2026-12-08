import AudioToolbox
import CoreAudio
import Foundation

/// Every other app's sound, which can be silenced and let back through.
protocol OtherAppsSound: AnyObject {
    /// Stop every other app's audio reaching the speakers.
    ///
    /// - Returns: whether it is now silent. False when macOS would not allow
    ///   it, chiefly because System Audio Recording permission was refused.
    func silence() -> Bool

    /// Let it through again. Does nothing when it was not silenced.
    func unsilence()
}

/// Silences other apps through a Core Audio process tap: a global tap,
/// excluding Earshot itself, whose mute behaviour takes their audio and sends
/// none of it to the hardware.
///
/// A tap rather than the output device's own mute or volume, which many
/// devices do not have — a USB DAC with a fixed output has neither — and which
/// would be the user's setting to put back. A tap leaves both alone, works on
/// any device, and goes away with the process that made it: if Earshot quits
/// or crashes mid-sentence, the sound comes back on its own.
///
/// The tap sits in a private aggregate device whose input is read and thrown
/// away. Reading is what the System Audio Recording permission is asked for
/// on — the first time it starts, macOS prompts.
@available(macOS 14.2, *)
final class ProcessTapSilencer: OtherAppsSound {
    private var tap = AudioObjectID(kAudioObjectUnknown)
    private var aggregate = AudioObjectID(kAudioObjectUnknown)
    private var ioProc: AudioDeviceIOProcID?

    deinit {
        unsilence()
    }

    func silence() -> Bool {
        guard tap == AudioObjectID(kAudioObjectUnknown) else { return true }

        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: Self.ownProcess().map { [$0] } ?? [])
        description.name = "Earshot"
        description.isPrivate = true
        description.muteBehavior = .muted

        var tapID = AudioObjectID(kAudioObjectUnknown)
        guard AudioHardwareCreateProcessTap(description, &tapID) == noErr else { return false }
        tap = tapID

        guard startReading(tapUID: description.uuid.uuidString) else {
            unsilence()
            return false
        }
        return true
    }

    func unsilence() {
        if aggregate != AudioObjectID(kAudioObjectUnknown) {
            if let ioProc {
                AudioDeviceStop(aggregate, ioProc)
                AudioDeviceDestroyIOProcID(aggregate, ioProc)
            }
            AudioHardwareDestroyAggregateDevice(aggregate)
        }
        if tap != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyProcessTap(tap)
        }
        ioProc = nil
        aggregate = AudioObjectID(kAudioObjectUnknown)
        tap = AudioObjectID(kAudioObjectUnknown)
    }

    /// Put the tap in a private aggregate device clocked by the default output,
    /// and start an IO proc that discards what it reads.
    private func startReading(tapUID: String) -> Bool {
        guard let outputUID = Self.defaultOutputUID() else { return false }

        let description: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Earshot",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: tapUID, kAudioSubTapDriftCompensationKey: true]],
        ]

        var aggregateID = AudioObjectID(kAudioObjectUnknown)
        guard AudioHardwareCreateAggregateDevice(description as CFDictionary, &aggregateID) == noErr else { return false }
        aggregate = aggregateID

        var procID: AudioDeviceIOProcID?
        // The aggregate's output is the default output itself, which Earshot —
        // excluded from the tap — still plays to. Written as silence explicitly
        // rather than trusted to arrive cleared.
        let status = AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, nil) { _, _, _, output, _ in
            for buffer in UnsafeMutableAudioBufferListPointer(output) {
                if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) }
            }
        }
        guard status == noErr, let procID else { return false }
        ioProc = procID

        return AudioDeviceStart(aggregateID, procID) == noErr
    }

    // MARK: - Core Audio lookups

    /// Earshot's own audio process, so the tap leaves it out.
    private static func ownProcess() -> AudioObjectID? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var pid = getpid()
        var process = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address,
                                                UInt32(MemoryLayout<pid_t>.size), &pid, &size, &process)
        guard status == noErr, process != AudioObjectID(kAudioObjectUnknown) else { return nil }
        return process
    }

    private static func defaultOutputUID() -> String? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var device = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr,
              device != AudioDeviceID(kAudioObjectUnknown) else { return nil }

        address.mSelector = kAudioDevicePropertyDeviceUID
        var uid: Unmanaged<CFString>?
        size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &uid) == noErr, let uid else { return nil }
        // Core Audio hands back a CFString the caller owns.
        return uid.takeRetainedValue() as String
    }
}

/// Before macOS 14.2 there are no process taps, so there is nothing to silence
/// with: the setting is inert rather than unavailable, and keeps its value for
/// a Mac that can honour it.
final class NoSilencer: OtherAppsSound {
    func silence() -> Bool { false }
    func unsilence() {}
}

enum OtherApps {
    /// The silencer this Mac can run.
    static func sound() -> OtherAppsSound {
        if #available(macOS 14.2, *) {
            return ProcessTapSilencer()
        }
        return NoSilencer()
    }
}
