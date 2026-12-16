enum PlayerDocument {
    static func html(_ video: String) -> String {
        guard MusicCatalog.valid(video) else { return "" }
        return """
        <!DOCTYPE html><html><head>
        <meta name="referrer" content="strict-origin-when-cross-origin">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>html,body,#player{margin:0;width:100%;height:100%;background:#000;border:none}</style>
        </head><body><div id="player"></div>
        <script>
        function send(kind, fields={}) {
            window.webkit.messageHandlers.music.postMessage({kind, ...fields});
        }
        let stalled = 0, last = -1, blocked = false, terminal = false;
        function fail(code) {
            if (terminal) return;
            terminal = true;
            send('error', {code});
        }
        function sample(timed = false) {
            if (terminal) return;
            const p = window.track;
            const state = p.getPlayerState(), time = p.getCurrentTime() || 0;
            if (state === 1) blocked = false;
            if (timed === true) {
                if (!blocked && [-1,1,3,5].includes(state) && Math.abs(time-last) < 0.01) stalled++;
                else stalled = 0;
                last = time;
                if (stalled >= 30) return fail(-1);
            }
            send('state', {state, time, duration:p.getDuration() || 0});
        }
        window.toggleTrack = () => {
            const p = window.track;
            if (!p || !p.getPlayerState) return;
            if ([1,3].includes(p.getPlayerState())) p.pauseVideo();
            else { blocked = false; stalled = 0; p.playVideo(); }
        };
        window.onYouTubeIframeAPIReady = () => {
            window.track = new YT.Player('player', {
                videoId:'\(video)', width:'100%', height:'100%',
                playerVars:{playsinline:1, controls:1, autoplay:1},
                events:{
                    onReady: e => { e.target.playVideo(); setInterval(() => sample(true), 500); },
                    onStateChange: sample,
                    onAutoplayBlocked: () => { blocked = true; send('blocked'); },
                    onError: e => fail(e?.data || 0)
                }
            });
        };
        </script><script src="https://www.youtube.com/iframe_api"></script></body></html>
        """
    }
}
