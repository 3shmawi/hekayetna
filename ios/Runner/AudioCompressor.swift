import AVFoundation
import Flutter

/// Compresses a WAV recording to mono AAC-LC in an .m4a file (spec 13), off
/// the main thread. The output keeps the input's sample rate.
final class AudioCompressor {
  private final class Job {
    private let lock = NSLock()
    private var value = false

    var cancelled: Bool {
      lock.lock()
      defer { lock.unlock() }
      return value
    }

    func cancel() {
      lock.lock()
      value = true
      lock.unlock()
    }
  }

  private enum Failure: Error {
    case noAudio
    case unsupportedBitrate
    case cannotConfigure
    case read
    case write
    case cancelled
  }

  private let queue = DispatchQueue(
    label: "com.mohager.hekayetna.audio_compressor", qos: .userInitiated)
  private let channel: FlutterMethodChannel
  private var running: Job?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "com.mohager.hekayetna/audio_compressor", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "compress":
      guard let args = call.arguments as? [String: Any],
        let wavPath = args["wavPath"] as? String,
        let outPath = args["outPath"] as? String,
        let bitrate = args["bitrate"] as? Int, bitrate > 0
      else {
        result(FlutterError(code: "bad_args", message: nil, details: nil))
        return
      }
      let job = Job()
      running = job
      queue.async {
        do {
          let value = try self.encode(
            URL(fileURLWithPath: wavPath), to: URL(fileURLWithPath: outPath),
            bitrate: bitrate, job: job)
          DispatchQueue.main.async { result(value) }
        } catch {
          // No description: it can quote file paths.
          let code = job.cancelled ? "cancelled" : "compress_failed"
          DispatchQueue.main.async {
            result(FlutterError(code: code, message: nil, details: nil))
          }
        }
      }
    case "cancel":
      running?.cancel()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// AVAssetWriter raises an Objective-C exception, which Swift cannot catch,
  /// for a bit rate the encoder refuses at this sample rate. Ask first, and
  /// take the highest rate it offers up to [wanted]; nil when there is none.
  private func supportedBitrate(sampleRate: Double, wanted: Int) -> Int? {
    var aac = AudioStreamBasicDescription(
      mSampleRate: sampleRate, mFormatID: kAudioFormatMPEG4AAC, mFormatFlags: 0,
      mBytesPerPacket: 0, mFramesPerPacket: 1024, mBytesPerFrame: 0,
      mChannelsPerFrame: 1, mBitsPerChannel: 0, mReserved: 0)
    guard
      let pcm = AVAudioFormat(
        commonFormat: .pcmFormatInt16, sampleRate: sampleRate, channels: 1, interleaved: true),
      let target = AVAudioFormat(streamDescription: &aac),
      let converter = AVAudioConverter(from: pcm, to: target),
      let rates = converter.applicableEncodeBitRates
    else { return nil }
    return rates.map { $0.intValue }.filter { $0 > 0 && $0 <= wanted }.max()
  }

  private func encode(_ input: URL, to output: URL, bitrate: Int, job: Job) throws
    -> [String: Int]
  {
    let asset = AVURLAsset(url: input)
    guard let track = asset.tracks(withMediaType: .audio).first,
      let first = track.formatDescriptions.first
    else { throw Failure.noAudio }
    let description = first as! CMAudioFormatDescription
    guard
      let stream = CMAudioFormatDescriptionGetStreamBasicDescription(description),
      stream.pointee.mSampleRate > 0
    else { throw Failure.noAudio }
    let sampleRate = stream.pointee.mSampleRate
    guard let rate = supportedBitrate(sampleRate: sampleRate, wanted: bitrate) else {
      throw Failure.unsupportedBitrate
    }

    let tmp = URL(fileURLWithPath: output.path + ".tmp")
    let files = FileManager.default
    try? files.removeItem(at: tmp)

    let reader = try AVAssetReader(asset: asset)
    let source = AVAssetReaderAudioMixOutput(
      audioTracks: [track],
      audioSettings: [
        AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: sampleRate,
        AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false,
        AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false,
      ])
    guard reader.canAdd(source) else { throw Failure.cannotConfigure }
    reader.add(source)

    let writer = try AVAssetWriter(outputURL: tmp, fileType: .m4a)
    writer.shouldOptimizeForNetworkUse = true
    let settings: [String: Any] = [
      AVFormatIDKey: kAudioFormatMPEG4AAC,
      AVSampleRateKey: sampleRate,
      AVNumberOfChannelsKey: 1,
      AVEncoderBitRateKey: rate,
    ]
    guard writer.canApply(outputSettings: settings, forMediaType: .audio) else {
      throw Failure.cannotConfigure
    }
    let sink = AVAssetWriterInput(mediaType: .audio, outputSettings: settings)
    sink.expectsMediaDataInRealTime = false
    guard writer.canAdd(sink) else { throw Failure.cannotConfigure }
    writer.add(sink)

    var finished = false
    defer {
      if !finished {
        reader.cancelReading()
        if writer.status == .writing { writer.cancelWriting() }
        try? files.removeItem(at: tmp)
      }
    }

    guard reader.startReading() else { throw Failure.read }
    guard writer.startWriting() else { throw Failure.write }
    writer.startSession(atSourceTime: .zero)

    while true {
      if job.cancelled { throw Failure.cancelled }
      if writer.status != .writing { throw Failure.write }
      guard sink.isReadyForMoreMediaData else {
        Thread.sleep(forTimeInterval: 0.005)
        continue
      }
      guard let buffer = source.copyNextSampleBuffer() else { break }
      guard sink.append(buffer) else { throw Failure.write }
    }
    guard reader.status == .completed else { throw Failure.read }

    sink.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    guard writer.status == .completed else { throw Failure.write }

    try? files.removeItem(at: output)
    try files.moveItem(at: tmp, to: output)
    finished = true

    let attributes = try files.attributesOfItem(atPath: output.path)
    let bytes = (attributes[.size] as? NSNumber)?.intValue ?? 0
    let seconds = CMTimeGetSeconds(asset.duration)
    let durationMs = seconds.isFinite ? Int(seconds * 1000) : 0
    return ["durationMs": durationMs, "bytes": bytes]
  }
}
