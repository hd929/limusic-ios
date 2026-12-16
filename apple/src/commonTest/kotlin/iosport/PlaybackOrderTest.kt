package iosport

import com.simohypers.limusic.domain.mediaservice.handler.RepeatState
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class PlaybackOrderTest {
    @Test fun queueEdges() {
        assertNull(nextIndex(-1, 0, 1, RepeatState.All))
        assertNull(nextIndex(2, 3, 1, RepeatState.None))
        assertEquals(0, nextIndex(2, 3, 1, RepeatState.All))
        assertEquals(2, nextIndex(0, 3, -1, RepeatState.All))
        assertEquals(1, nextIndex(1, 3, 1, RepeatState.One, ended = true))
        assertEquals(2, nextIndex(1, 3, 1, RepeatState.One))
    }
}
