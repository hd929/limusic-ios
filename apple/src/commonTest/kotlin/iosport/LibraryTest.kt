package iosport

import kotlin.test.*

class LibraryTest {
    @Test fun metadata() {
        val entry = Entry("1", "Spring", "Violin", "Seasons")
        assertTrue(entry.matches("  SPR viO sea  "))
        assertTrue(entry.matches(""))
        assertFalse(entry.matches("spring winter"))
    }

    @Test fun boundaries() {
        assertNull(adjacent(-1, 0, 1))
        assertNull(adjacent(0, 3, -1))
        assertNull(adjacent(2, 3, 1))
        assertEquals(1, adjacent(2, 3, -1))
        assertEquals(2, adjacent(1, 3, 1))
    }
}
