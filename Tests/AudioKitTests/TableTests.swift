// Copyright AudioKit. All Rights Reserved. Revision History at http://github.com/AudioKit/AudioKit/

import AudioKit
import XCTest

class TableTests: XCTestCase {
    func testDownSampleCount() {
        let ramp = (0 ..< 2048).map { Float($0) }
        let samples = ramp.downSample(to: 64)
        XCTAssertEqual(samples.count, 64)
        XCTAssertEqual(samples.last, 2016.5)

        let tables = Table.downSampleTables(inputTables: [Table(ramp)], to: 64)
        XCTAssertEqual(tables[0].content.count, 64)
    }

    @available(macOS 10.15, iOS 13.0, tvOS 13.0, *)
    func testReverseSawtooth() {
        let engine = AudioEngine()
        let input = PlaygroundOscillator(waveform: Table(.reverseSawtooth))
        engine.output = input
        input.start()
        let audio = engine.startTest(totalDuration: 1.0)
        audio.append(engine.render(duration: 1.0))
        testMD5(audio)
    }

    @available(macOS 10.15, iOS 13.0, tvOS 13.0, *)
    func testSawtooth() {
        let engine = AudioEngine()
        let input = PlaygroundOscillator(waveform: Table(.sawtooth))
        engine.output = input
        input.start()
        let audio = engine.startTest(totalDuration: 1.0)
        audio.append(engine.render(duration: 1.0))
        testMD5(audio)
    }

    /* Can't test due to sine differences on M1 chip
    func testSine() {
        let engine = AudioEngine()
        let input = PlaygroundOscillator(waveform: Table(.sine))
        engine.output = input
        // This is just the usual tested sine wave
        input.start()
        let audio = engine.startTest(totalDuration: 1.0)
        audio.append(engine.render(duration: 1.0))
        testMD5(audio)
    }
 */

    @available(macOS 10.15, iOS 13.0, tvOS 13.0, *)
    func testTriangle() {
        let engine = AudioEngine()
        let input = PlaygroundOscillator(waveform: Table(.triangle))
        engine.output = input
        input.start()
        let audio = engine.startTest(totalDuration: 1.0)
        audio.append(engine.render(duration: 1.0))
        testMD5(audio)
    }

    /* Can't test due to sine differences on M1 chip
    func testHarmonicWithPartialAmplitudes() {
        let engine = AudioEngine()
        let partialAmplitudes: [Float] = [0.8, 0.2, 0.3, 0.06, 0.12, 0.0015]
        let input = PlaygroundOscillator(waveform: Table(.harmonic(partialAmplitudes)))
        engine.output = input
        input.start()
        let audio = engine.startTest(totalDuration: 1.0)
        audio.append(engine.render(duration: 1.0))
        testMD5(audio)
    }
 */
}
