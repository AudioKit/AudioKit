// Copyright AudioKit. All Rights Reserved. Revision History at http://github.com/AudioKit/AudioKit/

#if !os(tvOS)
import AudioKit
import CoreMIDI
import XCTest

final class MIDIInstrumentTests: XCTestCase {
    private func endpointExists(_ endpoint: MIDIEndpointRef) -> Bool {
        var uniqueID: MIDIUniqueID = 0
        return endpoint != 0 && MIDIObjectGetIntegerProperty(endpoint, kMIDIPropertyUniqueID, &uniqueID) == noErr
    }

    // Clean up even when running the regression against an implementation that leaks.
    private func disposeIfPresent(_ endpoint: MIDIEndpointRef) {
        if endpointExists(endpoint) {
            MIDIEndpointDispose(endpoint)
        }
    }

    func testCallbackInstrumentReleasesItsEndpoint() {
        for _ in 0..<5 {
            weak var releasedInstrument: MIDICallbackInstrument?
            var endpoint: MIDIEndpointRef = 0
            defer { disposeIfPresent(endpoint) }

            autoreleasepool {
                let instrument = MIDICallbackInstrument(midiInputName: UUID().uuidString)
                releasedInstrument = instrument
                endpoint = instrument.midiIn
                XCTAssertTrue(endpointExists(endpoint))
            }

            XCTAssertNil(releasedInstrument)
            XCTAssertFalse(endpointExists(endpoint))
        }
    }

    func testReenablingMIDIReleasesPreviousEndpoint() throws {
        var instrument: MIDICallbackInstrument? = MIDICallbackInstrument(midiInputName: UUID().uuidString)
        let previous = try XCTUnwrap(instrument).midiIn
        defer { disposeIfPresent(previous) }
        XCTAssertTrue(endpointExists(previous))

        try XCTUnwrap(instrument).enableMIDI(name: UUID().uuidString)
        let current = try XCTUnwrap(instrument).midiIn
        defer { disposeIfPresent(current) }
        XCTAssertNotEqual(previous, current)
        XCTAssertFalse(endpointExists(previous))
        XCTAssertTrue(endpointExists(current))

        weak var releasedInstrument: MIDICallbackInstrument?
        releasedInstrument = instrument
        instrument = nil
        XCTAssertNil(releasedInstrument)
        XCTAssertFalse(endpointExists(current))
    }

    func testFailedReenablePreservesCurrentEndpoint() throws {
        var instrument: MIDICallbackInstrument? = MIDICallbackInstrument(midiInputName: UUID().uuidString)
        let endpoint = try XCTUnwrap(instrument).midiIn
        defer { disposeIfPresent(endpoint) }

        try XCTUnwrap(instrument).enableMIDI(0, name: UUID().uuidString)
        XCTAssertEqual(instrument?.midiIn, endpoint)
        XCTAssertTrue(endpointExists(endpoint))

        instrument = nil
        XCTAssertFalse(endpointExists(endpoint))
    }

    func testDoesNotDisposeExternallyAssignedEndpoint() throws {
        var client: MIDIClientRef = 0
        XCTAssertEqual(MIDIClientCreateWithBlock(UUID().uuidString as CFString, &client, nil), noErr)
        defer { MIDIClientDispose(client) }
        var borrowed: MIDIEndpointRef = 0
        XCTAssertEqual(MIDIDestinationCreateWithBlock(client, UUID().uuidString as CFString, &borrowed) { _, _ in }, noErr)
        defer { disposeIfPresent(borrowed) }

        var instrument: MIDICallbackInstrument? = MIDICallbackInstrument(midiInputName: UUID().uuidString)
        let owned = try XCTUnwrap(instrument).midiIn
        defer { disposeIfPresent(owned) }
        XCTAssertTrue(endpointExists(owned))
        try XCTUnwrap(instrument).midiIn = borrowed

        weak var releasedInstrument: MIDICallbackInstrument?
        releasedInstrument = instrument
        instrument = nil
        XCTAssertNil(releasedInstrument)
        XCTAssertFalse(endpointExists(owned))
        XCTAssertTrue(endpointExists(borrowed))
    }

    #if os(macOS) // Virtual MIDI message delivery is not reliable in the iOS simulator.
    func testCallbackStillReceivesMIDIEventsOnMainQueue() throws {
        var received = expectation(description: "MIDI event received")
        var instrument: MIDICallbackInstrument? = MIDICallbackInstrument(midiInputName: UUID().uuidString) { status, data1, data2 in
            XCTAssertTrue(Thread.isMainThread)
            XCTAssertEqual(status, 0x90)
            XCTAssertEqual(data1, 60)
            XCTAssertEqual(data2, 100)
            received.fulfill()
        }
        let previous = try XCTUnwrap(instrument).midiIn
        defer { disposeIfPresent(previous) }
        XCTAssertTrue(endpointExists(previous))

        var client: MIDIClientRef = 0
        XCTAssertEqual(MIDIClientCreateWithBlock(UUID().uuidString as CFString, &client, nil), noErr)
        defer { MIDIClientDispose(client) }
        var port: MIDIPortRef = 0
        XCTAssertEqual(MIDIOutputPortCreate(client, "TestOutput" as CFString, &port), noErr)
        defer { MIDIPortDispose(port) }

        func sendNote(to endpoint: MIDIEndpointRef) {
            var packetList = MIDIPacketList()
            let bytes: [UInt8] = [0x90, 60, 100]
            withUnsafeMutablePointer(to: &packetList) { pointer in
                let packet = MIDIPacketListInit(pointer)
                _ = MIDIPacketListAdd(pointer, MemoryLayout<MIDIPacketList>.size, packet, mach_absolute_time(), bytes.count, bytes)
                XCTAssertEqual(MIDISend(port, endpoint, pointer), noErr)
            }
        }

        sendNote(to: previous)
        wait(for: [received], timeout: 3)

        received = expectation(description: "MIDI event received after re-enabling")
        try XCTUnwrap(instrument).enableMIDI(name: UUID().uuidString)
        let current = try XCTUnwrap(instrument).midiIn
        defer { disposeIfPresent(current) }
        XCTAssertFalse(endpointExists(previous))
        sendNote(to: current)
        wait(for: [received], timeout: 3)

        instrument = nil
        XCTAssertFalse(endpointExists(current))
    }
    #endif
}
#endif
