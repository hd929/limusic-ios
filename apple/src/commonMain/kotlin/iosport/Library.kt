package iosport

import com.simohypers.limusic.domain.data.model.searchResult.songs.Album
import com.simohypers.limusic.domain.data.model.searchResult.songs.Artist

internal class Entry(val id: String, val title: String, artist: String, album: String) {
    val performer = Artist(null, artist)
    val record = Album(id = album, name = album)

    fun matches(query: String) = query.trim().split(' ').all { term ->
        listOf(title, performer.name, record.name).any { it.contains(term, ignoreCase = true) }
    }
}

internal fun playbackTime(seconds: Double): String {
    if (!seconds.isFinite() || seconds < 0) return "0:00"
    val value = seconds.toLong()
    return "${value / 60}:${(value % 60).toString().padStart(2, '0')}"
}

internal fun adjacent(index: Int, size: Int, delta: Int): Int? =
    (index + delta).takeIf { index in 0 until size && it in 0 until size }
