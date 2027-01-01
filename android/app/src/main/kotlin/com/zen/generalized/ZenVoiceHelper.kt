package com.zen.generalized

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import java.io.File
import java.util.UUID

/**
 * Lightweight native Android voice note recorder & player using built-in
 * MediaRecorder (AAC/M4A) and MediaPlayer — zero external dependencies.
 */
object ZenVoiceHelper {
    private var recorder: MediaRecorder? = null
    private var currentRecordPath: String? = null
    private var recordStartMs: Long = 0L

    private var player: MediaPlayer? = null
    private var currentPlayPath: String? = null
    private var onPlaybackCompleted: (() -> Unit)? = null

    fun startRecording(context: Context): String {
        stopPlayback()
        cancelRecording()

        val dir = File(context.filesDir, "voice_notes")
        if (!dir.exists()) dir.mkdirs()
        val outFile = File(dir, "${UUID.randomUUID()}.m4a")

        val mr = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(context)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }

        mr.setAudioSource(MediaRecorder.AudioSource.MIC)
        mr.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
        mr.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
        mr.setAudioEncodingBitRate(64000)
        mr.setAudioSamplingRate(44100)
        mr.setOutputFile(outFile.absolutePath)
        mr.prepare()
        mr.start()

        recorder = mr
        currentRecordPath = outFile.absolutePath
        recordStartMs = System.currentTimeMillis()
        return outFile.absolutePath
    }

    fun stopRecording(): Map<String, Any?>? {
        val mr = recorder ?: return null
        val path = currentRecordPath
        val elapsedSec = ((System.currentTimeMillis() - recordStartMs) / 1000L)
            .toInt()
            .coerceAtLeast(1)
        recorder = null
        currentRecordPath = null
        try {
            mr.stop()
        } catch (_: Throwable) {
            // Short tap (<300ms) can throw RuntimeException on stop
            try { mr.release() } catch (_: Throwable) {}
            if (path != null) try { File(path).delete() } catch (_: Throwable) {}
            return null
        }
        try {
            mr.release()
        } catch (_: Throwable) {}
        if (path == null) return null
        val f = File(path)
        if (!f.exists() || f.length() == 0L) return null
        return mapOf(
            "path" to path,
            "durationSec" to elapsedSec
        )
    }

    fun cancelRecording() {
        val mr = recorder
        val path = currentRecordPath
        recorder = null
        currentRecordPath = null
        if (mr != null) {
            try { mr.stop() } catch (_: Throwable) {}
            try { mr.release() } catch (_: Throwable) {}
        }
        if (path != null) {
            try { File(path).delete() } catch (_: Throwable) {}
        }
    }

    fun play(path: String, onComplete: () -> Unit): Map<String, Any?> {
        if (currentPlayPath == path && player != null) {
            val mp = player!!
            if (!mp.isPlaying) {
                mp.start()
            }
            return currentPlaybackState()
        }

        stopPlayback()
        onPlaybackCompleted = onComplete

        val mp = MediaPlayer().apply {
            setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            setDataSource(path)
            prepare()
            setOnCompletionListener {
                val cb = onPlaybackCompleted
                stopPlayback()
                cb?.invoke()
            }
            start()
        }
        player = mp
        currentPlayPath = path
        return currentPlaybackState()
    }

    fun pause(): Map<String, Any?> {
        try {
            player?.let { if (it.isPlaying) it.pause() }
        } catch (_: Throwable) {}
        return currentPlaybackState()
    }

    fun seekTo(positionMs: Int): Map<String, Any?> {
        try {
            player?.seekTo(positionMs.coerceAtLeast(0))
        } catch (_: Throwable) {}
        return currentPlaybackState()
    }

    fun stopPlayback() {
        val mp = player
        player = null
        currentPlayPath = null
        onPlaybackCompleted = null
        if (mp != null) {
            try { if (mp.isPlaying) mp.stop() } catch (_: Throwable) {}
            try { mp.release() } catch (_: Throwable) {}
        }
    }

    fun currentPlaybackState(): Map<String, Any?> {
        val mp = player
        val path = currentPlayPath
        if (mp == null || path == null) {
            return mapOf(
                "isPlaying" to false,
                "path" to null,
                "positionMs" to 0,
                "durationMs" to 0
            )
        }
        val playing = try { mp.isPlaying } catch (_: Throwable) { false }
        val pos = try { mp.currentPosition } catch (_: Throwable) { 0 }
        val dur = try { mp.duration } catch (_: Throwable) { 0 }
        return mapOf(
            "isPlaying" to playing,
            "path" to path,
            "positionMs" to pos,
            "durationMs" to dur
        )
    }
}
