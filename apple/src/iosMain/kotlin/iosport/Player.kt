package iosport

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.ComposeUIViewController
import platform.UIKit.UIViewController
import com.simohypers.limusic.ui.icon.*

interface AudioHost {
    fun pick()
    fun start(id: String, title: String, artist: String)
    fun toggle()
    fun seek(seconds: Double)
}

class LibraryController(private val host: AudioHost) {
    private val library = mutableStateListOf<Entry>()
    private var queue by mutableStateOf(emptyList<Entry>())
    private var index by mutableStateOf(-1)
    private var playing by mutableStateOf(false)
    private var position by mutableStateOf(0.0)
    private var duration by mutableStateOf(0.0)
    private var error by mutableStateOf("")

    fun add(id: String, title: String, artist: String, album: String) {
        if (library.none { it.id == id }) library.add(Entry(id, title, artist, album))
    }

    fun report(message: String) { error = message }

    fun update(active: Boolean, elapsed: Double, length: Double) {
        playing = active
        position = elapsed
        duration = length
    }

    fun move(delta: Int): Boolean {
        val next = adjacent(index, queue.size, delta) ?: return false
        select(next)
        return true
    }

    private fun select(i: Int) {
        index = i
        error = ""
        update(false, 0.0, 0.0)
        val item = queue[i]
        host.start(item.id, item.title, item.performer.name)
    }

    fun screen(): UIViewController = ComposeUIViewController {
        val accent = Color(0xFFFF7396)
        val colors = if (isSystemInDarkTheme()) darkColorScheme(primary = accent)
                     else lightColorScheme(primary = Color(0xFFA10935))
        MaterialTheme(colorScheme = colors) {
            Surface(Modifier.fillMaxSize()) {
                Column(Modifier.safeContentPadding().padding(horizontal = 18.dp)) {
                    var query by remember { mutableStateOf("") }
                    var showQueue by remember { mutableStateOf(false) }
                    var expanded by remember { mutableStateOf(false) }
                    val current = queue.getOrNull(index)
                    if (!expanded) {
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("LiMusic", style = MaterialTheme.typography.headlineLarge, color = colors.primary)
                            Button(onClick = { host.pick() }) { Text("Import audio") }
                        }
                        if (error.isNotEmpty()) Text(error, color = colors.error)
                        if (!showQueue) {
                            OutlinedTextField(query, { query = it }, Modifier.fillMaxWidth(),
                                label = { Text("Song, album or artist") }, singleLine = true)
                        }
                        val results = remember(library.size, query, showQueue, queue) {
                            if (showQueue) queue else library.filter { it.matches(query) }
                        }
                        Text(if (showQueue) "Queue" else "On this iPhone", Modifier.padding(vertical = 12.dp),
                            style = MaterialTheme.typography.titleLarge)
                        if (results.isEmpty()) Text(if (library.isEmpty()) "Import music from Files to start listening." else "No matches")
                        LazyColumn(Modifier.weight(1f)) {
                            items(results, key = { it.id }) { item ->
                                Column(Modifier.fillMaxWidth().clickable {
                                    queue = results
                                    select(results.indexOf(item))
                                }.padding(vertical = 12.dp)) {
                                    Text(item.title, color = if (item == current) colors.primary else colors.onSurface)
                                    Text(listOf(item.performer.name, item.record.name).filter { it.isNotBlank() }.joinToString(" · "),
                                        style = MaterialTheme.typography.bodySmall)
                                }
                            }
                        }
                    }
                    if (current != null) {
                        if (expanded) {
                            TextButton(onClick = { expanded = false; showQueue = false }) { Text("Back to library") }
                            Spacer(Modifier.weight(1f))
                            Text(current.title, style = MaterialTheme.typography.headlineLarge, color = colors.primary)
                            Text(current.performer.name, style = MaterialTheme.typography.titleLarge)
                            Text(current.record.name, style = MaterialTheme.typography.bodyLarge)
                            Spacer(Modifier.weight(1f))
                            Text("Track ${index + 1} of ${queue.size}")
                            if (error.isNotEmpty()) Text(error, color = colors.error)
                        } else {
                            HorizontalDivider()
                            Column(Modifier.fillMaxWidth().clickable { expanded = true }.padding(vertical = 8.dp)) {
                                Text(current.title, maxLines = 1, style = MaterialTheme.typography.titleMedium)
                                if (current.performer.name.isNotBlank()) Text(current.performer.name, maxLines = 1)
                            }
                        }
                        var drag by remember(current) { mutableStateOf<Float?>(null) }
                        if (duration > 0) Slider(
                            value = drag ?: (position / duration).toFloat().coerceIn(0f, 1f),
                            onValueChange = { drag = it },
                            onValueChangeFinished = { drag?.let { host.seek(it * duration) }; drag = null }
                        )
                        if (expanded) {
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(playbackTime(drag?.let { it * duration } ?: position))
                                Text(playbackTime(duration))
                            }
                        }
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            IconButton({ move(-1) }, enabled = index > 0) { Icon(LimusicIcons.SkipPrevious, "Previous") }
                            FilledIconButton({ host.toggle() }) { Icon(if (playing) LimusicIcons.Pause else LimusicIcons.PlayArrow, if (playing) "Pause" else "Play") }
                            IconButton({ move(1) }, enabled = index < queue.lastIndex) { Icon(LimusicIcons.SkipNext, "Next") }
                            IconButton({
                                showQueue = expanded || !showQueue
                                expanded = false
                            }) {
                                if (!expanded && showQueue) Text("Home") else Icon(LimusicIcons.QueueMusic, "Queue")
                            }
                        }
                    }
                }
            }
        }
    }
}
