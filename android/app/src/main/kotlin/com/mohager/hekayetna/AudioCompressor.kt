package com.mohager.hekayetna

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Compresses a 16-bit PCM WAV recording to AAC-LC in an MP4 container (spec 13), off the main
 * thread. The output keeps the input's sample rate and channel count.
 */
class AudioCompressor(messenger: BinaryMessenger) {
  private val executor = Executors.newSingleThreadExecutor()
  private val main = Handler(Looper.getMainLooper())
  private var running: AtomicBoolean? = null

  init {
    MethodChannel(messenger, "com.mohager.hekayetna/audio_compressor")
        .setMethodCallHandler { call, result ->
          when (call.method) {
            "compress" -> {
              val wavPath = call.argument<String>("wavPath")
              val outPath = call.argument<String>("outPath")
              val bitrate = call.argument<Int>("bitrate")
              if (wavPath == null || outPath == null || bitrate == null || bitrate <= 0) {
                result.error("bad_args", null, null)
              } else {
                val cancelled = AtomicBoolean(false)
                running = cancelled
                executor.execute { run(wavPath, outPath, bitrate, cancelled, result) }
              }
            }
            "cancel" -> {
              running?.set(true)
              result.success(null)
            }
            else -> result.notImplemented()
          }
        }
  }

  private fun run(
      wavPath: String,
      outPath: String,
      bitrate: Int,
      cancelled: AtomicBoolean,
      result: MethodChannel.Result,
  ) {
    val tmp = File("$outPath.tmp")
    try {
      val durationMs = encode(File(wavPath), tmp, bitrate, cancelled)
      val out = File(outPath)
      if (!tmp.renameTo(out)) throw IOException("rename failed")
      val bytes = out.length()
      main.post {
        result.success(mapOf("durationMs" to durationMs.toInt(), "bytes" to bytes.toInt()))
      }
    } catch (e: Throwable) {
      tmp.delete()
      val code = if (cancelled.get()) "cancelled" else "compress_failed"
      // Only the class name: messages can quote file paths.
      val name = e.javaClass.simpleName
      main.post { result.error(code, name, null) }
    }
  }

  private class Wav(val channels: Int, val sampleRate: Int, val dataStart: Long, val dataBytes: Long)

  /** Walks the RIFF chunks; the sizes are checked against the real file length. */
  private fun parse(file: RandomAccessFile): Wav {
    val length = file.length()
    val head = ByteArray(12)
    file.readFully(head)
    require(String(head, 0, 4, Charsets.US_ASCII) == "RIFF") { "not RIFF" }
    require(String(head, 8, 4, Charsets.US_ASCII) == "WAVE") { "not WAVE" }
    var channels = 0
    var sampleRate = 0
    var bits = 0
    var offset = 12L
    val chunk = ByteArray(8)
    while (offset + 8 <= length) {
      file.seek(offset)
      file.readFully(chunk)
      val id = String(chunk, 0, 4, Charsets.US_ASCII)
      val size =
          ByteBuffer.wrap(chunk, 4, 4).order(ByteOrder.LITTLE_ENDIAN).int.toLong() and 0xFFFFFFFFL
      if (id == "fmt ") {
        require(size >= 16 && offset + 8 + 16 <= length) { "short fmt" }
        val fmt = ByteArray(16)
        file.readFully(fmt)
        val values = ByteBuffer.wrap(fmt).order(ByteOrder.LITTLE_ENDIAN)
        val tag = values.getShort(0).toInt() and 0xFFFF
        // 1 is PCM, 0xFFFE the extensible form of it.
        require(tag == 1 || tag == 0xFFFE) { "not PCM" }
        channels = values.getShort(2).toInt()
        sampleRate = values.getInt(4)
        bits = values.getShort(14).toInt()
      } else if (id == "data") {
        require(channels in 1..2 && sampleRate in 8000..96000 && bits == 16) { "unsupported" }
        val start = offset + 8
        val frame = channels * 2L
        val available = minOf(size, length - start)
        return Wav(channels, sampleRate, start, available - available % frame)
      }
      offset += 8 + size + (size and 1L)
    }
    throw IllegalArgumentException("no data chunk")
  }

  /** Returns the length of the audio in milliseconds. */
  private fun encode(input: File, output: File, bitrate: Int, cancelled: AtomicBoolean): Long {
    return RandomAccessFile(input, "r").use { file ->
      val wav = parse(file)
      require(wav.dataBytes > 0) { "no audio" }
      val frameSize = wav.channels * 2
      val format =
          MediaFormat.createAudioFormat(
              MediaFormat.MIMETYPE_AUDIO_AAC, wav.sampleRate, wav.channels)
      format.setInteger(
          MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
      format.setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
      format.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, CHUNK)

      val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
      var muxer: MediaMuxer? = null
      var muxing = false
      try {
        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()
        output.delete()
        val writer = MediaMuxer(output.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        muxer = writer
        var track = -1
        val info = MediaCodec.BufferInfo()
        val pcm = ByteArray(CHUNK)
        var remaining = wav.dataBytes
        var framesSent = 0L
        var inputDone = false
        var idle = 0
        file.seek(wav.dataStart)
        while (true) {
          if (cancelled.get()) throw InterruptedException()
          if (!inputDone) {
            val index = codec.dequeueInputBuffer(TIMEOUT_US)
            if (index >= 0) {
              val buffer = checkNotNull(codec.getInputBuffer(index))
              buffer.clear()
              var count = minOf(minOf(buffer.remaining(), pcm.size).toLong(), remaining).toInt()
              count -= count % frameSize
              if (count > 0) {
                file.readFully(pcm, 0, count)
                buffer.put(pcm, 0, count)
              }
              remaining -= count.toLong()
              inputDone = remaining <= 0L
              codec.queueInputBuffer(
                  index,
                  0,
                  count,
                  framesSent * 1_000_000L / wav.sampleRate,
                  if (inputDone) MediaCodec.BUFFER_FLAG_END_OF_STREAM else 0)
              framesSent += count / frameSize
            }
          }
          val index = codec.dequeueOutputBuffer(info, TIMEOUT_US)
          if (index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
            check(!muxing) { "format changed twice" }
            track = writer.addTrack(codec.outputFormat)
            writer.start()
            muxing = true
          } else if (index >= 0) {
            idle = 0
            val buffer = checkNotNull(codec.getOutputBuffer(index))
            // The codec config is already in the track format.
            if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) info.size = 0
            if (info.size > 0) {
              check(muxing) { "no output format" }
              buffer.position(info.offset)
              buffer.limit(info.offset + info.size)
              writer.writeSampleData(track, buffer, info)
            }
            codec.releaseOutputBuffer(index, false)
            if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
          } else if (inputDone) {
            // A codec that never signals the end must not hang the queue.
            check(++idle < MAX_IDLE) { "encoder stalled" }
          }
        }
        writer.stop()
        muxing = false
        framesSent * 1000L / wav.sampleRate
      } finally {
        if (muxing) runCatching { muxer?.stop() }
        runCatching { muxer?.release() }
        runCatching { codec.stop() }
        codec.release()
      }
    }
  }

  private companion object {
    const val CHUNK = 16384
    const val TIMEOUT_US = 10_000L
    const val MAX_IDLE = 1000
  }
}
