package iosport

import com.simohypers.limusic.domain.mediaservice.handler.RepeatState

internal fun nextIndex(index: Int, size: Int, step: Int, repeat: RepeatState, ended: Boolean = false): Int? {
    if (index !in 0 until size) return null
    if (ended && repeat == RepeatState.One) return index
    return adjacent(index, size, step) ?: if (repeat == RepeatState.All) (index + step).mod(size) else null
}
