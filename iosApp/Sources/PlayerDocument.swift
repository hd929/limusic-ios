enum PlayerDocument {
    static func html(_ video: String) -> String {
        guard MusicCatalog.valid(video) else { return "" }
        return """
        <!DOCTYPE html><html><head>
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>html,body,#player{margin:0;width:100%;height:100%;background:#000;border:none}</style>
        </head><body><div id="player"></div>
        <script>
        function send(kind, fields={}) {
            window.webkit.messageHandlers.music.postMessage({kind, ...fields});
        }
        function sample() {
            const p = window.track;
            send('state', {state:p.getPlayerState(), time:p.getCurrentTime() || 0, duration:p.getDuration() || 0});
        }
        window.toggleTrack = () => {
            const p = window.track;
            if (!p || !p.getPlayerState) return;
            if ([1,3].includes(p.getPlayerState())) p.pauseVideo();
            else p.playVideo();
        };
        window.onYouTubeIframeAPIReady = () => {
            window.track = new YT.Player('player', {
                videoId:'\(video)', width:'100%', height:'100%',
                playerVars:{playsinline:1, controls:1, autoplay:1},
                events:{
                    onReady: e => { e.target.playVideo(); setInterval(sample, 500); },
                    onStateChange: sample,
                    onAutoplayBlocked: () => send('blocked'),
                    onError: () => send('error')
                }
            });
        };
        </script><script src="https://www.youtube.com/iframe_api"></script></body></html>
        """
    }
}
