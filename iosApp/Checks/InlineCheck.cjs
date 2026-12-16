// Run the actual generated document with a deterministic player double.
const assert = require("node:assert/strict");
const html = require("node:fs").readFileSync("/tmp/limusic-inline.html", "utf8");
const messages = [];
let options, tick, state = -1, time = 0;
const player = {
  getPlayerState: () => state, getCurrentTime: () => time, getDuration: () => 180,
  playVideo() { state = 1 }, pauseVideo() { state = 2 }, seekTo(t) { time = t }
};
const window = { webkit: { messageHandlers: { music: { postMessage: m => messages.push(m) } } } };
const YT = { Player: function (_, args) { options = args; return player } };
require("node:vm").runInNewContext(html.split("<script>")[1].split("</script>")[0],
  { window, YT, setInterval: cb => { tick = cb } });
window.onYouTubeIframeAPIReady();
assert.equal(options.videoId, "abc12345678");
assert.equal(options.playerVars.playsinline, 1);
options.events.onReady({ target: player });
tick();
assert.equal(messages.at(-1).state, 1);
window.toggleTrack();
tick();
assert.equal(messages.at(-1).state, 2);
window.toggleTrack();
window.track.seekTo(42, true);
tick();
assert.equal(messages.at(-1).time, 42);
assert.equal(messages.at(-1).state, 1);
state = 0;
options.events.onStateChange();
assert.equal(messages.at(-1).state, 0);
options.events.onAutoplayBlocked();
assert.equal(messages.at(-1).kind, "blocked");
state = -1;
for (let i = 0; i < 36; i++) tick();
assert.notEqual(messages.at(-1).kind, "error");
window.toggleTrack();
state = 3;
for (let i = 0; i < 32; i++) tick();
assert.equal(messages.at(-1).code, -1);
const count = messages.length;
options.events.onError({data:150});
assert.equal(messages.length, count);
assert.equal(messages.at(-1).kind, "error");
console.log("Inline bridge checks passed");
