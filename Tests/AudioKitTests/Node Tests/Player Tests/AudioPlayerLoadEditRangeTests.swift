import AVFoundation
import XCTest

@testable import AudioKit

/// Loading a file while playing restarts playback with the new file's edit range.
class AudioPlayerLoadEditRangeTests: XCTestCase {
    var tempFiles: [URL] = []

    override func setUp() {
        Settings.sampleRate = 44100
    }

    override func tearDown() {
        for url in tempFiles {
            try? FileManager.default.removeItem(at: url)
        }
        tempFiles = []
    }

    /// A sine tone that plays each of `frequencies` in turn for `segmentDuration` seconds
    func makeBuffer(frequencies: [Double],
                    segmentDuration: Double = 1.0,
                    sampleRate: Double = 44100,
                    channels: AVAudioChannelCount = 2) -> AVAudioPCMBuffer
    {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: channels)!
        let segmentLength = Int(segmentDuration * sampleRate)
        let frameCount = AVAudioFrameCount(segmentLength * frequencies.count)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        for channel in 0 ..< Int(channels) {
            let samples = buffer.floatChannelData![channel]
            for frame in 0 ..< Int(frameCount) {
                let frequency = frequencies[frame / segmentLength]
                samples[frame] = Float(0.5 * sin(2 * .pi * frequency * Double(frame) / sampleRate))
            }
        }
        return buffer
    }

    func makeFile(frequencies: [Double],
                  segmentDuration: Double = 1.0,
                  sampleRate: Double = 44100,
                  channels: AVAudioChannelCount = 2) throws -> AVAudioFile
    {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("AudioPlayerLoadEditRangeTests-\(UUID().uuidString).caf")
        tempFiles.append(url)
        let buffer = makeBuffer(frequencies: frequencies,
                                segmentDuration: segmentDuration,
                                sampleRate: sampleRate,
                                channels: channels)
        do {
            let file = try AVAudioFile(forWriting: url, settings: buffer.format.settings)
            try file.write(from: buffer)
        }
        return try AVAudioFile(forReading: url)
    }

    /// Frequency of the first channel, estimated from its upward zero crossings
    func frequency(of buffer: AVAudioPCMBuffer) -> Double {
        let samples = buffer.floatChannelData![0]
        var crossings = 0
        for frame in 1 ..< Int(buffer.frameLength) where samples[frame - 1] < 0 && samples[frame] >= 0 {
            crossings += 1
        }
        return Double(crossings) * buffer.format.sampleRate / Double(buffer.frameLength)
    }


    func testLoadWhilePlayingDoesNotKeepPreviousEditEnd() throws {
        let engine = AudioEngine()
        let player = AudioPlayer()
        engine.output = player
        _ = engine.startTest(totalDuration: 2.0)

        try player.load(file: makeFile(frequencies: [440, 440, 440]))
        player.editEndTime = 0.5
        player.play()
        _ = engine.render(duration: 0.2)

        try player.load(file: makeFile(frequencies: [1000, 1000, 1000]))
        XCTAssertEqual(player.status, .playing)
        XCTAssertEqual(player.editEndTime, player.duration)

        // Play the new file past the previous file's edit end
        _ = engine.render(duration: 0.7)
        let audio = engine.render(duration: 0.3)
        XCTAssertEqual(frequency(of: audio), 1000, accuracy: 25)
    }

    func testLoadWhilePlayingDoesNotKeepPreviousEditStart() throws {
        let engine = AudioEngine()
        let player = AudioPlayer()
        engine.output = player
        _ = engine.startTest(totalDuration: 2.0)

        try player.load(file: makeFile(frequencies: [440, 440, 440]))
        player.editStartTime = 1.0
        player.play()
        _ = engine.render(duration: 0.2)

        // The new file plays 500 Hz for its first second and 1100 Hz after that
        try player.load(file: makeFile(frequencies: [500, 1100, 1100]))
        XCTAssertEqual(player.status, .playing)

        let audio = engine.render(duration: 0.3)
        XCTAssertEqual(frequency(of: audio), 500, accuracy: 25)
    }
}
