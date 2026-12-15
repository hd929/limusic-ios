package iosport

import androidx.compose.foundation.*
import androidx.compose.ui.graphics.toComposeImageBitmap
import androidx.compose.ui.layout.ContentScale
import kotlin.io.encoding.Base64
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.Alignment
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.sp
import platform.Foundation.NSUserDefaults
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
    fun search(query: String)
    fun webSearch(query: String)
    fun localHour(): Int
    fun artwork(id: String): String?
    fun pick()
    fun start(id: String, title: String, artist: String)
    fun toggle()
    fun seek(seconds: Double)
}

class LibraryController(private val host: AudioHost) {
    private val prefs = NSUserDefaults.standardUserDefaults
    private var liked by mutableStateOf(prefs.stringArrayForKey("liked")?.filterIsInstance<String>().orEmpty())
    private var recent by mutableStateOf(prefs.stringArrayForKey("recent")?.filterIsInstance<String>().orEmpty())
    private val library = mutableStateListOf<Entry>()
    private var queue by mutableStateOf(emptyList<Entry>())
    private var index by mutableStateOf(-1)
    private var playing by mutableStateOf(false)
    private var position by mutableStateOf(0.0)
    private var duration by mutableStateOf(0.0)
    private var error by mutableStateOf("")

    private val online = mutableStateListOf<Entry>()
    private var fetching by mutableStateOf(false)
    private var unavailable by mutableStateOf(false)
    private val covers = mutableStateMapOf<String, Int>()

    fun coverReady(key: String) { covers[key] = (covers[key] ?: 0) + 1 }

    fun result(video: String, title: String, artist: String) {
        online.add(Entry("yt:" + video, title, artist, "YouTube Music"))
    }

    fun finished(failed: Boolean) {
        fetching = false
        unavailable = failed
    }

    private fun searchMusic(text: String) {
        online.clear()
        fetching = text.isNotBlank()
        unavailable = false
        host.search(text.trim())
    }

    private fun persist(item: Entry) {
        if (!item.id.startsWith("yt:")) return
        prefs.setObject(listOf(item.title, item.performer.name), forKey = item.id)
    }

    private fun restore(id: String): Entry? {
        if (!id.startsWith("yt:")) return library.firstOrNull { it.id == id }
        val fields = prefs.stringArrayForKey(id)?.filterIsInstance<String>() ?: return null
        if (fields.size != 2) return null
        return Entry(id, fields[0], fields[1], "YouTube Music")
    }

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
        persist(item)
        recent = (listOf(item.id) + (recent - item.id)).take(40)
        prefs.setObject(recent, forKey = "recent")
        host.start(item.id, item.title, item.performer.name)
    }

    private fun favorite(item: Entry) {
        persist(item)
        liked = if (item.id in liked) liked - item.id else liked + item.id
        prefs.setObject(liked, forKey = "liked")
    }

    @Composable
    private fun Heart(item: Entry) {
        val saved = item.id in liked
        IconButton({ favorite(item) }) {
            Icon(if (saved) LimusicIcons.Favorite else LimusicIcons.FavoriteBorder,
                if (saved) "Bỏ yêu thích" else "Yêu thích",
                tint = if (saved) Rose else Ink)
        }
    }

    @Composable
    private fun Transport(large: Boolean) {
        if (large) IconButton({ move(-1) }, enabled = index > 0) {
            Icon(LimusicIcons.SkipPrevious, "Bài trước", Modifier.size(36.dp))
        }
        FilledIconButton({ host.toggle() }, Modifier.size(if (large) 68.dp else 42.dp)) {
            Icon(if (playing) LimusicIcons.Pause else LimusicIcons.PlayArrow,
                if (playing) "Tạm dừng" else "Phát", Modifier.size(if (large) 38.dp else 24.dp))
        }
        IconButton({ move(1) }, enabled = index < queue.lastIndex) {
            Icon(LimusicIcons.SkipNext, "Bài tiếp", Modifier.size(if (large) 36.dp else 26.dp))
        }
    }

    fun screen(): UIViewController = ComposeUIViewController {
        MaterialTheme(colorScheme = darkColorScheme(primary = Rose, onPrimary = Color.White,
            surface = Night, background = Night, onSurface = Ink, onBackground = Ink)) {
            var tab by remember { mutableStateOf(0) }
            var query by remember { mutableStateOf("") }
            var filter by remember { mutableStateOf(0) }
            var album by remember { mutableStateOf<String?>(null) }
            var expanded by remember { mutableStateOf(false) }
            var showQueue by remember { mutableStateOf(false) }
            val current = queue.getOrNull(index)
            var topic by remember { mutableStateOf("V-Pop") }
            var submitted by remember { mutableStateOf("") }
            val remote = tab != 2 && !showQueue
            val term = if (tab == 0) topic else submitted
            val focus = androidx.compose.ui.platform.LocalFocusManager.current
            LaunchedEffect(tab, topic, submitted) {
                searchMusic(if (tab == 2) "" else term)
            }
            val greeting = remember {
                when (host.localHour()) {
                    in 0..4 -> "Chào buổi khuya"
                    in 5..11 -> "Chào buổi sáng"
                    in 12..17 -> "Chào buổi chiều"
                    else -> "Chào buổi tối"
                }
            }
            val albums = remember(library.size) {
                library.filter { it.record.name.isNotBlank() }.groupBy { it.record.name }
            }
            val results = when {
                showQueue -> queue
                remote -> online.toList()
                album != null -> albums[album.orEmpty()].orEmpty()
                filter == 1 -> liked.mapNotNull { restore(it) }
                filter == 2 -> recent.mapNotNull { restore(it) }
                else -> library.toList()
            }
            val labels = listOf("Trang chủ", "Tìm kiếm", "Thư viện")
            val icons = listOf(LimusicIcons.Home, LimusicIcons.Search, LimusicIcons.LibraryMusic)
            val filters = if (tab == 0) listOf("V-Pop", "K-Pop", "Lofi", "Acoustic", "EDM", "Rap Việt") else listOf("Tất cả", "Yêu thích", "Gần đây")
            Surface(Modifier.fillMaxSize()) {
                Column(Modifier.safeDrawingPadding().imePadding()) {
                    if (!expanded || current == null) {
                        Row(Modifier.fillMaxWidth().height(72.dp).padding(horizontal = 16.dp),
                            verticalAlignment = Alignment.CenterVertically) {
                            Text(when {
                                showQueue -> "Hàng đợi"
                                tab == 0 -> greeting
                                else -> labels[tab]
                            }, Modifier.weight(1f), fontSize = 27.sp, fontWeight = FontWeight.Bold,
                                maxLines = 1, overflow = TextOverflow.Ellipsis)
                            if (showQueue) TextButton({ showQueue = false }) { Text("Xong") }
                            else if (tab == 0) IconButton({ tab = 1 }) { Icon(LimusicIcons.Search, "Tìm nhạc") }
                            else if (tab == 2) IconButton({ host.pick() }) { Icon(LimusicIcons.Add, "Thêm nhạc") }
                        }
                        if (!showQueue && tab == 1) {
                            val submit = {
                                focus.clearFocus()
                                if (submitted == query.trim()) searchMusic(submitted)
                                else submitted = query.trim()
                            }
                            OutlinedTextField(query, { query = it }, Modifier.fillMaxWidth().padding(horizontal = 16.dp),
                                placeholder = { Text("Tìm trên YouTube Music") },
                                trailingIcon = {
                                    IconButton({ submit() }, enabled = query.isNotBlank()) {
                                        Icon(LimusicIcons.Search, "Tìm kiếm")
                                    }
                                },
                                keyboardOptions = androidx.compose.foundation.text.KeyboardOptions(
                                    imeAction = androidx.compose.ui.text.input.ImeAction.Search),
                                keyboardActions = androidx.compose.foundation.text.KeyboardActions(onSearch = { submit() }),
                                shape = CircleShape, singleLine = true)
                        } else if (!showQueue) {
                            Row(Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp),
                                horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                filters.forEachIndexed { i, name ->
                                    val active = if (tab == 0) topic == name else filter == i && album == null
                                    Text(name, Modifier.clip(CircleShape).background(if (active) Ink else CardBg)
                                        .clickable { if (tab == 0) topic = name else { filter = i; album = null } }.padding(horizontal = 17.dp, vertical = 10.dp),
                                        color = if (active) Night else Ink, fontSize = 14.sp)
                                }
                            }
                        }
                        if (error.isNotEmpty()) Text(error, Modifier.padding(16.dp), color = Rose)
                        key(tab, filter, term, album, showQueue) {
                            LazyColumn(Modifier.weight(1f), contentPadding = PaddingValues(vertical = 14.dp)) {
                                if (!showQueue && tab == 2 && album == null && filter == 0 && albums.isNotEmpty()) {
                                    item {
                                        Heading("Album")
                                        LazyRow(contentPadding = PaddingValues(horizontal = 16.dp),
                                            horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                                            items(albums.keys.toList()) { name ->
                                                val first = albums.getValue(name).first()
                                                Column(Modifier.width(142.dp).clickable { album = name }) {
                                                    Cover(first, Modifier.size(142.dp))
                                                    Caption(name, first.performer.name, Modifier.padding(top = 8.dp))
                                                }
                                            }
                                        }
                                    }
                                }
                                if (remote && results.isEmpty()) {
                                    item {
                                        Column(Modifier.fillMaxWidth().padding(24.dp),
                                            horizontalAlignment = Alignment.CenterHorizontally) {
                                            Spacer(Modifier.height(22.dp))
                                            if (fetching) CircularProgressIndicator()
                                            else {
                                                Icon(LimusicIcons.Search, null, Modifier.size(48.dp), tint = Rose)
                                                Spacer(Modifier.height(18.dp))
                                                Text(when {
                                                    term.isBlank() -> "Nhập tên bài hát hoặc nghệ sĩ"
                                                    unavailable -> "Chưa kết nối được YouTube Music"
                                                    else -> "Không tìm thấy bài hát"
                                                }, fontWeight = FontWeight.Bold)
                                                if (term.isNotBlank()) {
                                                    Button({ host.webSearch(term) }) { Text("Tìm trên YouTube Music") }
                                                    TextButton({ searchMusic(term) }) { Text("Thử lại") }
                                                }
                                            }
                                        }
                                    }
                                } else if (results.isEmpty()) {
                                    item {
                                        Column(Modifier.fillMaxWidth().padding(24.dp),
                                            horizontalAlignment = Alignment.CenterHorizontally) {
                                            Cover(null, Modifier.widthIn(max = 234.dp).fillMaxWidth().aspectRatio(1f))
                                            Spacer(Modifier.height(22.dp))
                                            Text(when {
                                                library.isEmpty() && filter == 0 -> "Thêm nhạc vào LiMusic"
                                                tab == 1 -> "Không tìm thấy bài hát"
                                                filter == 1 -> "Chạm vào trái tim để lưu bài hát"
                                                else -> "Chưa có bài hát gần đây"
                                            }, fontWeight = FontWeight.Bold, fontSize = 19.sp)
                                            Spacer(Modifier.height(12.dp))
                                            if (library.isEmpty() && filter == 0) {
                                                Button({ host.pick() }) {
                                                    Icon(LimusicIcons.Add, null)
                                                    Text("Chọn nhạc từ Tệp")
                                                }
                                            }
                                        }
                                    }
                                } else {
                                    item {
                                        Row(Modifier.fillMaxWidth().padding(end = 12.dp),
                                            verticalAlignment = Alignment.CenterVertically) {
                                            Box(Modifier.weight(1f)) {
                                                Heading(when {
                                                    showQueue -> "${index + 1} / ${results.size}"
                                                    tab == 0 -> topic
                                                    tab == 1 -> "Kết quả · $submitted"
                                                    else -> album ?: if (filter == 0) "Trên iPhone" else filters[filter]
                                                })
                                            }
                                            if (!showQueue) IconButton({ queue = results.shuffled(); select(0) }) {
                                                Icon(LimusicIcons.Shuffle, "Phát ngẫu nhiên", tint = Rose)
                                            }
                                        }
                                    }
                                    itemsIndexed(results, key = { _, item -> item.id }) { i, item ->
                                        Row(Modifier.fillMaxWidth().clickable {
                                            focus.clearFocus()
                                            queue = results
                                            select(i)
                                        }.padding(start = 16.dp, end = 6.dp, top = 7.dp, bottom = 7.dp),
                                            verticalAlignment = Alignment.CenterVertically) {
                                            Cover(item, Modifier.size(52.dp))
                                            Caption(item.title, item.performer.name.ifBlank { item.record.name },
                                                Modifier.weight(1f).padding(horizontal = 12.dp), item.id == current?.id)
                                            Heart(item)
                                        }
                                    }
                                }
                            }
                        }
                        if (current != null) {
                            Column(Modifier.padding(horizontal = 10.dp).clip(RoundedCornerShape(18.dp))
                                .background(CardBg).clickable { expanded = true }) {
                                Row(Modifier.fillMaxWidth().padding(8.dp), verticalAlignment = Alignment.CenterVertically) {
                                    Cover(current, Modifier.size(46.dp))
                                    Caption(current.title, current.performer.name, Modifier.weight(1f).padding(horizontal = 10.dp))
                                    Transport(false)
                                }
                                if (duration > 0) Box(Modifier.fillMaxWidth((position / duration).toFloat().coerceIn(0f, 1f))
                                    .height(2.dp).background(Rose))
                            }
                        }
                        Row(Modifier.fillMaxWidth().padding(vertical = 6.dp)) {
                            labels.forEachIndexed { i, name ->
                                val active = tab == i && !showQueue
                                Column(Modifier.weight(1f).clickable {
                                    tab = i; showQueue = false; filter = 0; album = null
                                }.padding(vertical = 6.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                                    Icon(icons[i], null, tint = if (active) Rose else Muted)
                                    Text(name, color = if (active) Ink else Muted, fontSize = 12.sp)
                                }
                            }
                        }
                    } else {
                        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 22.dp),
                            horizontalAlignment = Alignment.CenterHorizontally) {
                            Row(Modifier.fillMaxWidth().height(64.dp), verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.SpaceBetween) {
                                TextButton({ expanded = false }) { Text("Thu nhỏ") }
                                Text("Đang phát", fontWeight = FontWeight.Bold)
                                IconButton({ expanded = false; showQueue = true }) {
                                    Icon(LimusicIcons.QueueMusic, "Hàng đợi")
                                }
                            }
                            Cover(current, Modifier.widthIn(max = 370.dp).fillMaxWidth().aspectRatio(1f))
                            Spacer(Modifier.height(24.dp))
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Caption(current.title, current.performer.name, Modifier.weight(1f), large = true)
                                Heart(current)
                            }
                            if (error.isNotEmpty()) Text(error, color = Rose)
                            var drag by remember(current) { mutableStateOf<Float?>(null) }
                            Slider(value = drag ?: if (duration > 0) (position / duration).toFloat().coerceIn(0f, 1f) else 0f,
                                enabled = duration > 0, onValueChange = { drag = it },
                                onValueChangeFinished = { drag?.let { host.seek(it * duration) }; drag = null })
                            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(playbackTime(drag?.let { it * duration } ?: position), color = Muted)
                                Text(playbackTime(duration), color = Muted)
                            }
                            Row(Modifier.fillMaxWidth().padding(vertical = 20.dp),
                                horizontalArrangement = Arrangement.SpaceEvenly, verticalAlignment = Alignment.CenterVertically) {
                                Transport(true)
                            }
                        }
                    }
                }
            }
        }
    }

    @Composable
    private fun Cover(item: Entry?, modifier: Modifier) {
        val image = remember(item?.id, item?.let { covers[it.id] }) {
            item?.let { host.artwork(it.id) }?.let { encoded ->
                runCatching { org.jetbrains.skia.Image.makeFromEncoded(Base64.decode(encoded)).toComposeImageBitmap() }.getOrNull()
            }
        }
        if (image != null) {
            Image(image, null, modifier.clip(RoundedCornerShape(12)), contentScale = ContentScale.Crop)
        } else Placeholder(item?.seed() ?: "LiMusic", modifier)
    }
}

private val Night = Color(0xFF0C090C)
private val CardBg = Color(0xFF1D161D)
private val Rose = Color(0xFFFF2056)
private val Ink = Color(0xFFFAFAFA)
private val Muted = Color(0xFFA89EA8)

private fun Entry.seed() = record.name.ifBlank { title }

@Composable
private fun Heading(name: String) {
    Text(name, Modifier.padding(16.dp), fontSize = 22.sp, fontWeight = FontWeight.Bold,
        maxLines = 1, overflow = TextOverflow.Ellipsis)
}

@Composable
private fun Caption(title: String, artist: String, modifier: Modifier, active: Boolean = false, large: Boolean = false) {
    Column(modifier) {
        Text(title, fontSize = if (large) 24.sp else 16.sp, fontWeight = FontWeight.SemiBold,
            maxLines = 1, overflow = TextOverflow.Ellipsis, color = if (active) Rose else Ink)
        if (artist.isNotBlank()) Text(artist, color = Muted, fontSize = if (large) 17.sp else 13.sp,
            maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun Placeholder(seed: String, modifier: Modifier) {
    val hue = if (seed == "LiMusic") 344f else (seed.hashCode() and 65535) % 360f
    Box(modifier.clip(RoundedCornerShape(12)).background(Brush.linearGradient(listOf(
        Color.hsv(hue, .74f, .96f), Color.hsv((hue + 325f) % 360f, .9f, .48f), CardBg
    ))), contentAlignment = Alignment.Center) {
        Icon(LimusicIcons.Album, null, Modifier.fillMaxSize(.54f), tint = Color.White.copy(alpha = .86f))
    }
}
