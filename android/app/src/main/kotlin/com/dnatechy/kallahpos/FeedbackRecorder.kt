package com.dnatechy.kallahpos

import android.graphics.Bitmap
import android.graphics.Paint
import android.graphics.Rect
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.view.Surface
import java.io.File
import java.nio.ByteBuffer

/**
 * Strictly in-app H.264 + AAC MP4 recorder backed by Android's built-in
 * MediaCodec + MediaMuxer. Receives RGBA frames captured from Flutter's
 * RepaintBoundary at ~15 fps and muxes the companion microphone AAC (.m4a)
 * track when finishing. Zero external dependencies and zero MediaProjection.
 */
class FeedbackRecorder {
    private val lock = Any()
    private var encoder: MediaCodec? = null
    private var inputSurface: Surface? = null
    private var videoOnlyMuxer: MediaMuxer? = null
    private var videoTrackIndex = -1
    private var muxerStarted = false
    private var videoTempPath: String? = null
    private var finalOutputPath: String? = null
    private var targetWidth = 0
    private var targetHeight = 0
    private var frameCount = 0
    private var firstPtsUs = -1L
    private var lastPtsUs = -1L
    private val paint = Paint(Paint.FILTER_BITMAP_FLAG)

    fun start(outputPath: String, width: Int, height: Int, fps: Int) {
        synchronized(lock) {
            releaseLocked()
            val safeW = ((width.coerceIn(160, 720)) / 16) * 16
            val safeH = ((height.coerceIn(160, 1280)) / 16) * 16
            val safeFps = fps.coerceIn(5, 24)
            targetWidth = safeW
            targetHeight = safeH
            finalOutputPath = outputPath
            val tmpVideo = "${outputPath}.video.mp4"
            videoTempPath = tmpVideo
            File(tmpVideo).parentFile?.mkdirs()

            val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, safeW, safeH).apply {
                setInteger(
                    MediaFormat.KEY_COLOR_FORMAT,
                    MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface
                )
                setInteger(MediaFormat.KEY_BIT_RATE, 650_000)
                setInteger(MediaFormat.KEY_FRAME_RATE, safeFps)
                setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            }
            val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            val surface = codec.createInputSurface()
            codec.start()

            encoder = codec
            inputSurface = surface
            videoOnlyMuxer = MediaMuxer(tmpVideo, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            videoTrackIndex = -1
            muxerStarted = false
            frameCount = 0
            firstPtsUs = -1L
            lastPtsUs = -1L
        }
    }

    fun addFrame(rgbaBytes: ByteArray, width: Int, height: Int) {
        synchronized(lock) {
            val codec = encoder ?: return
            val surface = inputSurface ?: return
            if (width <= 0 || height <= 0 || rgbaBytes.size < width * height * 4) return

            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            try {
                bitmap.copyPixelsFromBuffer(ByteBuffer.wrap(rgbaBytes))
                val canvas = surface.lockCanvas(null)
                try {
                    val dst = Rect(0, 0, targetWidth, targetHeight)
                    canvas.drawBitmap(bitmap, null, dst, paint)
                } finally {
                    surface.unlockCanvasAndPost(canvas)
                }
                frameCount++
                drainEncoderLocked(codec, endOfStream = false)
            } finally {
                bitmap.recycle()
            }
        }
    }

    fun finish(audioPath: String?): String? {
        synchronized(lock) {
            val codec = encoder
            val tmpVideo = videoTempPath
            val finalPath = finalOutputPath
            if (codec == null || tmpVideo == null || finalPath == null) {
                releaseLocked()
                return null
            }
            try {
                if (frameCount > 0) {
                    codec.signalEndOfInputStream()
                    drainEncoderLocked(codec, endOfStream = true)
                }
            } finally {
                releaseLocked()
            }

            val videoFile = File(tmpVideo)
            if (!videoFile.isFile || videoFile.length() <= 0L) {
                videoFile.delete()
                return null
            }
            val audioFile = if (!audioPath.isNullOrBlank()) File(audioPath) else null
            val hasAudio = audioFile != null && audioFile.isFile && audioFile.length() > 128L

            if (!hasAudio) {
                val dest = File(finalPath)
                if (dest.exists()) dest.delete()
                return if (videoFile.renameTo(dest)) dest.absolutePath else videoFile.absolutePath
            }

            return try {
                muxVideoAndAudio(videoFile.absolutePath, audioFile.absolutePath, finalPath)
                videoFile.delete()
                finalPath
            } catch (_: Exception) {
                // Fallback to video-only MP4 if audio mux fails on an unusual device codec.
                val dest = File(finalPath)
                if (dest.exists()) dest.delete()
                if (videoFile.renameTo(dest)) dest.absolutePath else videoFile.absolutePath
            }
        }
    }

    fun cancel() {
        synchronized(lock) {
            val tmp = videoTempPath
            val out = finalOutputPath
            releaseLocked()
            if (tmp != null) File(tmp).delete()
            if (out != null) File(out).delete()
        }
    }

    private fun drainEncoderLocked(codec: MediaCodec, endOfStream: Boolean) {
        val muxer = videoOnlyMuxer ?: return
        val bufferInfo = MediaCodec.BufferInfo()
        val timeoutUs = if (endOfStream) 10_000L else 0L
        var loops = 0
        while (loops++ < 256) {
            val idx = codec.dequeueOutputBuffer(bufferInfo, timeoutUs)
            if (idx == MediaCodec.INFO_TRY_AGAIN_LATER) {
                if (!endOfStream) break
            } else if (idx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                if (!muxerStarted) {
                    videoTrackIndex = muxer.addTrack(codec.outputFormat)
                    muxer.start()
                    muxerStarted = true
                }
            } else if (idx >= 0) {
                val encodedData = codec.getOutputBuffer(idx)
                if (encodedData != null) {
                    if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                        bufferInfo.size = 0
                    }
                    if (bufferInfo.size > 0 && muxerStarted && videoTrackIndex >= 0) {
                        encodedData.position(bufferInfo.offset)
                        encodedData.limit(bufferInfo.offset + bufferInfo.size)
                        if (firstPtsUs < 0L) firstPtsUs = bufferInfo.presentationTimeUs
                        var normPts = bufferInfo.presentationTimeUs - firstPtsUs
                        if (normPts <= lastPtsUs) normPts = lastPtsUs + 1_000L
                        lastPtsUs = normPts
                        bufferInfo.presentationTimeUs = normPts
                        muxer.writeSampleData(videoTrackIndex, encodedData, bufferInfo)
                    }
                }
                codec.releaseOutputBuffer(idx, false)
                if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                    break
                }
            }
        }
    }

    private fun muxVideoAndAudio(videoPath: String, audioPath: String, outputPath: String) {
        val vExtractor = MediaExtractor()
        val aExtractor = MediaExtractor()
        val outFile = File(outputPath)
        if (outFile.exists()) outFile.delete()
        val muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var muxerRunning = false
        try {
            vExtractor.setDataSource(videoPath)
            var vSrcTrack = -1
            var vFormat: MediaFormat? = null
            for (i in 0 until vExtractor.trackCount) {
                val f = vExtractor.getTrackFormat(i)
                if (f.getString(MediaFormat.KEY_MIME)?.startsWith("video/") == true) {
                    vSrcTrack = i
                    vFormat = f
                    break
                }
            }
            aExtractor.setDataSource(audioPath)
            var aSrcTrack = -1
            var aFormat: MediaFormat? = null
            for (i in 0 until aExtractor.trackCount) {
                val f = aExtractor.getTrackFormat(i)
                if (f.getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true) {
                    aSrcTrack = i
                    aFormat = f
                    break
                }
            }
            if (vSrcTrack < 0 || vFormat == null) throw IllegalStateException("Missing video track")
            vExtractor.selectTrack(vSrcTrack)
            val vDstTrack = muxer.addTrack(vFormat)
            val aDstTrack = if (aSrcTrack >= 0 && aFormat != null) {
                aExtractor.selectTrack(aSrcTrack)
                muxer.addTrack(aFormat)
            } else {
                -1
            }
            muxer.start()
            muxerRunning = true

            val buffer = ByteBuffer.allocate(256 * 1024)
            val info = MediaCodec.BufferInfo()
            var firstVideoPts = -1L
            var maxVideoPts = 0L
            while (true) {
                val size = vExtractor.readSampleData(buffer, 0)
                if (size < 0) break
                val rawPts = vExtractor.sampleTime.coerceAtLeast(0L)
                if (firstVideoPts < 0L) firstVideoPts = rawPts
                val normPts = (rawPts - firstVideoPts).coerceAtLeast(0L)
                info.offset = 0
                info.size = size
                info.presentationTimeUs = normPts
                info.flags = vExtractor.sampleFlags
                if (normPts > maxVideoPts) maxVideoPts = normPts
                muxer.writeSampleData(vDstTrack, buffer, info)
                vExtractor.advance()
            }
            if (aDstTrack >= 0) {
                var firstAudioPts = -1L
                while (true) {
                    val size = aExtractor.readSampleData(buffer, 0)
                    if (size < 0) break
                    val rawPts = aExtractor.sampleTime.coerceAtLeast(0L)
                    if (firstAudioPts < 0L) firstAudioPts = rawPts
                    val pts = (rawPts - firstAudioPts).coerceAtLeast(0L)
                    if (maxVideoPts > 0L && pts > maxVideoPts + 500_000L) break
                    info.offset = 0
                    info.size = size
                    info.presentationTimeUs = pts
                    info.flags = aExtractor.sampleFlags
                    muxer.writeSampleData(aDstTrack, buffer, info)
                    aExtractor.advance()
                }
            }
        } finally {
            try { if (muxerRunning) muxer.stop() } catch (_: Exception) {}
            try { muxer.release() } catch (_: Exception) {}
            try { vExtractor.release() } catch (_: Exception) {}
            try { aExtractor.release() } catch (_: Exception) {}
        }
    }

    private fun releaseLocked() {
        try { encoder?.stop() } catch (_: Exception) {}
        try { encoder?.release() } catch (_: Exception) {}
        try { inputSurface?.release() } catch (_: Exception) {}
        try { if (muxerStarted) videoOnlyMuxer?.stop() } catch (_: Exception) {}
        try { videoOnlyMuxer?.release() } catch (_: Exception) {}
        encoder = null
        inputSurface = null
        videoOnlyMuxer = null
        videoTrackIndex = -1
        muxerStarted = false
    }
}
