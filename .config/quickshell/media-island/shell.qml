pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Hyprland

ShellRoot {
    PanelWindow {
        id: win
        screen: Quickshell.screens[0] || null
        property int clockOffset: 58
        property int topOffset: 7
        property int compactWidth: 80
        property int compactHeight: 24
        property int expandedWidth: Math.min(prefs.width, Math.max(300, screen ? Math.floor(screen.width / 2 - clockOffset - 10) : prefs.width))
        property int expandedHeight: prefs.height
        property bool pinned: false
        property bool previewOpen: false
        property bool suppressHover: false
        property bool followLyrics: true
        readonly property bool expanded: pinned || previewOpen
        // One continuous animation drives the entire morph, including reversals.
        property real reveal: expanded ? 1 : 0
        Behavior on reveal {
            NumberAnimation { duration: win.prefs.animation; easing.type: Easing.InOutCubic }
        }
        property real wavePhase: 0
        NumberAnimation on wavePhase {
            from: 0; to: 6.283185307179586
            duration: 1450; loops: Animation.Infinite
            running: win.playing && win.visible
        }
        property var prefs: ({accent:true,reactive:true,karaoke:true,crossfade:true,marquee:true,fullscreen:true,fallback:true,cache:true,font:'JetBrainsMono Nerd Font Mono',fontDelta:0,width:460,height:158,animation:520,color:'#d6d6d6',language:'auto'})
        readonly property string uiFont: prefs.font
        function fontFor(value) {
            return /[\u0B80-\u0BFF]/.test(String(value || '')) ? 'Noto Sans Tamil' : uiFont;
        }
        readonly property string baseDir: Quickshell.env('HOME') + '/.config/quickshell/media-island/'
        property bool settingsOpen: false
        property var variants: []
        property int variantIndex: 0
        property bool instrumental: false
        readonly property var currentVariant: variants[variantIndex] || null
        readonly property bool synced: !!currentVariant && currentVariant.synced
        readonly property color accentColor: prefs.accent && artwork ? artwork.accent : prefs.color
        property var chosenPlayer: null
        property var allPlayers: {
            let result=[];
            for (let p of Mpris.players.values) if (p && !(p.dbusName || '').includes('playerctld') && p.trackTitle) result.push(p);
            return result;
        }
        property real audioLevel: -1
        Behavior on audioLevel { NumberAnimation { duration: 75 } }
        readonly property real waveAmplitude: prefs.reactive && audioLevel >= 0 ? 0.2 + 0.8 * audioLevel : 1
        readonly property bool fullscreenHere: prefs.fullscreen && !!Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.hasFullscreen && (!screen || !Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === screen.name)
        function fontSize(n) { return Math.max(6,n + prefs.fontDelta); }
        function setPref(k,v) {
            let copy=Object.assign({},prefs); copy[k]=v; prefs=copy;
            Quickshell.execDetached(['python3',baseDir+'state.py','set',k,JSON.stringify(v)]);
            if (k==='language') selectLanguage();
            if (k==='fallback' || k==='cache') refreshLyrics();
        }
        function selectLanguage() {
            let i=variants.findIndex(v=>v.language===prefs.language);
            variantIndex=i<0?0:i; resumeLive();
        }
        function cycleLanguage() {
            if (variants.length < 2) return;
            let next=(variantIndex+1)%variants.length;
            setPref('language',variants[next].language);
        }
        function nextSource() {
            if (!allPlayers.length) return;
            chosenPlayer=allPlayers[(allPlayers.indexOf(player)+1)%allPlayers.length];
        }
        function seekTo(t) {
            if (!player || !player.canSeek || !player.positionSupported) return;
            let target=Math.max(0,Math.min(duration,t)); player.position=target; position=target; resumeLive();
        }
        function rateStep(d) {
            if (!player || !player.canControl || player.maxRate <= player.minRate) return;
            player.rate=Math.max(player.minRate,Math.min(player.maxRate,Math.round((player.rate+d)*100)/100));
        }
        function escapeText(t) { return String(t).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;'); }
        function karaokeText(line, active, now) {
            if (!active || !prefs.karaoke || !line.words || !line.words.length) return line.text || '♪';
            return line.words.map(w=>'<font color="'+(now>=w.time ? accentColor.toString() : '#898989')+'">'+escapeText(w.text)+'</font>').join('');
        }
        function openSettings() { pinned=true; previewOpen=true; settingsOpen=true; }
        onFullscreenHereChanged: { if (fullscreenHere && panelHover) closePanel(); }
        Process {
            id: loadPrefs
            command: ['python3',win.baseDir+'state.py','settings']
            running: true
            stdout: StdioCollector { onStreamFinished: { try { win.prefs=Object.assign({},win.prefs,JSON.parse(text)); win.selectLanguage(); } catch(e) {} } }
        }
        Process {
            id: spectrum
            command: ['sh','-c','command -v cava >/dev/null 2>&1 && exec cava -p "$1"','media-island-cava',win.baseDir+'cava.conf']
            running: win.prefs.reactive && win.playing && win.visible
            stdout: SplitParser {
                onRead: data => {
                    let values=data.trim().split(';').filter(v=>v.trim()!=='').map(Number).filter(v=>isFinite(v));
                    if (values.length) { let peak=values.reduce((a,b)=>Math.max(a,b),0); let mean=values.reduce((a,b)=>a+b,0)/values.length; win.audioLevel=Math.min(1,(peak*0.6+mean*0.4)/1000); }
                }
            }
            onRunningChanged: if (!running) win.audioLevel=-1
        }
        IpcHandler {
            target: 'mediaIsland'
            function toggle(): void { if(win.expanded) win.closePanel(); else if(win.player) { win.pinned=true; win.previewOpen=true; } }
            function open(): void { if(win.player) { win.pinned=true; win.previewOpen=true; } }
            function close(): void { win.closePanel(); }
            function playPause(): void { if(win.player && win.player.canTogglePlaying) win.player.togglePlaying(); }
            function next(): void { if(win.player && win.player.canGoNext) win.player.next(); }
            function previous(): void { if(win.player && win.player.canGoPrevious) win.player.previous(); }
            function source(): void { win.nextSource(); }
            function settings(): void { if(win.player) win.openSettings(); }
            function language(): void { win.cycleLanguage(); }
            function refresh(): void { win.refreshLyrics(); }
            function delayLyrics(): void { if (win.synced) win.setLyricDelay(win.lyricDelay + 0.5); }
            function advanceLyrics(): void { if (win.synced) win.setLyricDelay(win.lyricDelay - 0.5); }
            function resetLyrics(): void { if (win.synced) win.setLyricDelay(0); }
        }
        readonly property string displaySong: cleanSong(song, artist)
        function cleanSong(title, uploader) {
            let head = (title || '').split('|')[0].trim();
            let parts = head.split(/\s+[-–—]\s+/);
            let label = /sony music|think music|saregama|t[- ]?series|zee music|aditya music|music south|lahari music/i.test(uploader || '');
            let tag = /\b(?:official(?:\s+(?:music|song|lyric(?:s)?))?\s+(?:video|audio)|(?:music|song|lyric(?:s)?)\s+video|video song|lyrics?|visualizer)\b/i;
            function strip(s) {
                return s.replace(/\s*[\[(](?:official[^\])]*|lyrics?|(?:music|song|lyric) video|audio|video|visualizer)[\])]/gi, '')
                    .replace(/\s*(?:[-–—:]\s*)?\b(?:official(?:\s+(?:music|song|lyric(?:s)?))?\s+(?:video|audio)|(?:music|song|lyric(?:s)?)\s+video|video song|lyrics?|visualizer)\b.*$/i, '')
                    .replace(/^[\s-–—:]+|[\s-–—:]+$/g, '');
            }
            if (parts.length > 1) {
                for (let i = 0; i < parts.length; ++i) {
                    if (tag.test(parts[i])) {
                        let name = strip(parts[i]);
                        if (name) return name;
                        if (i > 0 && strip(parts[i - 1])) return strip(parts[i - 1]);
                    }
                }
                if (!label || /^@/.test(parts[0])) return strip(parts.slice(1).join(' - ')) || head;
            }
            return strip(head) || head || 'Now playing';
        }
        function closePanel() {
            settingsOpen = false;
            suppressHover = panelHover.hovered;
            hoverClose.stop();
            pinned = false;
            previewOpen = false;
            resumeLive();
        }
        function pauseFollow() {
            followLyrics = false;
            resumeTimer.restart();
        }
        function resumeLive() {
            if (resumeTimer) resumeTimer.stop();
            followLyrics = true;
            if (lines) lines.followCurrent(false);
        }
        property var player: {
            if (chosenPlayer && allPlayers.indexOf(chosenPlayer)>=0) return chosenPlayer;
            let paused = null;
            for (let p of Mpris.players.values) {
                if (!p || (p.dbusName || '').includes('playerctld') || !p.trackTitle) continue;
                if (p.isPlaying) return p;
                if (!paused && p.playbackState === MprisPlaybackState.Paused) paused = p;
            }
            return paused;
        }
        readonly property bool playing: !!player && player.isPlaying
        readonly property string song: player ? player.trackTitle : ''
        readonly property string artist: player ? player.trackArtist : ''
        readonly property real duration: player && player.lengthSupported ? player.length : 0
        readonly property string trackKey: player ? JSON.stringify([song, artist, Math.round(duration)]) : ''
        property real position: 0
        // Positive correction delays lyric display; negative advances it.
        property real lyricDelay: 0
        property var trackDelays: ({})
        property bool showSyncNotice: false
        readonly property real lyricPosition: position - lyricDelay
        function updatePosition() {
            if (!player) return;
            let p = Number(player.position);
            if (isFinite(p)) position = Math.max(0, p);
        }
        function setLyricDelay(value) {
            if (!synced) return;
            lyricDelay = Math.max(-30, Math.min(30, Math.round(value * 10) / 10));
            if (trackKey) {
                trackDelays[trackKey] = lyricDelay;
                Quickshell.execDetached(['python3',baseDir+'state.py','offset',song,artist,String(duration),String(lyricDelay)]);
            }
            updatePosition();
            resumeLive();
            showSyncNotice = true;
            syncNoticeTimer.restart();
        }
        Timer { id: syncNoticeTimer; interval: 1800; onTriggered: win.showSyncNotice = false }
        readonly property var lyrics: currentVariant ? currentVariant.lines : []
        property string requestedKey: ''
        property bool forceRefresh: false
        function refreshLyrics() { forceRefresh=true; requestedKey=''; }
        property string requestKey: ''
        readonly property int lyricIndex: {
            if (!synced) return -1;
            let found = -1;
            for (let i = 0; i < lyrics.length; ++i) {
                if (lyrics[i].time > lyricPosition) break;
                found = i;
            }
            return found;
        }
        readonly property bool instrumentalBreak: instrumental || (synced && lyrics.length > 0 && ((lyricIndex < 0 && lyrics[0].time > 2) || (lyricIndex >= 0 && !String(lyrics[lyricIndex].text || '').trim())))
        function stamp(seconds) {
            let s = Math.max(0, Math.floor(seconds || 0));
            return Math.floor(s / 60) + ':' + ('0' + s % 60).slice(-2);
        }
        onTrackKeyChanged: {
            variants = [];
            variantIndex = 0;
            instrumental = false;
            requestedKey = '';
            lyricDelay = trackDelays[trackKey] || 0;
            showSyncNotice = false;
            position = player ? player.position : 0;
            followLyrics = true;
            resumeTimer.stop();
            if (!player) {
                pinned = false;
                previewOpen = false;
                suppressHover = false;
            }
        }
        visible: !!player && !fullscreenHere && (playing || expanded || reveal > 0.001)
        anchors { top: true; left: true }
        margins { top: win.topOffset; left: win.screen ? Math.round(win.screen.width / 2 + win.clockOffset) : win.clockOffset }
        implicitWidth: Math.round(compactWidth + (expandedWidth - compactWidth) * reveal)
        implicitHeight: Math.round(compactHeight + (expandedHeight - compactHeight) * reveal)
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "media-island-solid"
        color: 'transparent'
        focusable: false

        Timer {
            id: hoverClose
            interval: 180
            onTriggered: {
                if (!panelHover.hovered) {
                    win.previewOpen = false;
                    if (!win.pinned) win.resumeLive();
                }
            }
        }
        Timer {
            id: resumeTimer
            interval: 8000
            onTriggered: {
                if (lines.dragging || lines.flicking) restart();
                else win.resumeLive();
            }
        }
        Process {
            id: fetcher
            stdout: StdioCollector {
                onStreamFinished: {
                    if (win.requestKey !== win.trackKey) return;
                    try {
                        let data=JSON.parse(text); win.variants=data.variants || []; win.instrumental=!!data.instrumental;
                        if (!(win.trackKey in win.trackDelays)) win.lyricDelay=Number(data.offset)||0;
                        win.selectLanguage();
                    } catch (e) { win.variants=[]; }
                }
            }
        }
        // Refresh the actual MPRIS position, including non-linear seeks.
        Connections {
            target: win.player
            function onPositionChanged() { win.updatePosition(); }
            function onPlaybackStateChanged() { win.updatePosition(); }
        }
        Timer {
            interval: 100
            running: win.visible && win.expanded && !!win.player
            repeat: true
            triggeredOnStart: true
            onTriggered: {
                win.updatePosition();
                if (!fetcher.running && win.duration > 0 && win.requestedKey !== win.trackKey) {
                    win.requestedKey = win.trackKey;
                    win.requestKey = win.trackKey;
                    fetcher.command = ['python3', Quickshell.env('HOME') + '/.config/quickshell/media-island/lyrics.py', '--bundle', win.song, win.artist, String(win.duration)].concat(win.forceRefresh ? ['--refresh'] : []);
                    win.forceRefresh=false;
                    fetcher.running = true;
                }
            }
        }

        component ControlButton: Rectangle {
            id: control
            property string glyph: ''
            property bool available: true
            signal activated()
            width: 25; height: 21; radius: 6
            color: pointer.containsMouse && available ? '#292929' : 'transparent'
            opacity: available ? 1 : 0.35
            Text { anchors.centerIn: parent; text: control.glyph; font.family: win.uiFont; font.pixelSize: win.fontSize(11); color: '#eeeeee' }
            MouseArea { id: pointer; anchors.fill: parent; hoverEnabled: true; enabled: control.available; cursorShape: Qt.PointingHandCursor; onClicked: control.activated() }
        }

        Rectangle {
            anchors.fill: parent
            radius: 12 + 5 * win.reveal
            color: '#080808'
            border.width: 1
            border.color: '#292929'
            clip: true

            HoverHandler {
                id: panelHover
                blocking: false
                onHoveredChanged: {
                    if (hovered) {
                        hoverClose.stop();
                        if (!win.suppressHover) win.previewOpen = true;
                    } else {
                        win.suppressHover = false;
                        hoverClose.restart();
                    }
                }
            }

            // Keep the same small click target visible after hover expands.
            Item {
                id: compact
                z: 2
                width: win.compactWidth; height: win.compactHeight
                Row {
                    anchors.fill: parent; anchors.leftMargin: 8 + 10 * win.reveal; anchors.rightMargin: 6; spacing: 5
                    // Decorative continuous, rounded waveform (not measured audio).
                    Canvas {
                        id: waveIcon
                        anchors.verticalCenter: parent.verticalCenter
                        width: 19; height: 14
                        property real phase: win.wavePhase
                        property color strokeAccent: win.accentColor
                        property real amplitude: win.waveAmplitude
                        onStrokeAccentChanged: requestPaint()
                        onAmplitudeChanged: requestPaint()
                        onPhaseChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        onPaint: {
                            let c = getContext('2d'); c.clearRect(0, 0, width, height);
                            c.strokeStyle = strokeAccent.toString(); c.lineWidth = 1.5;
                            c.lineCap = 'round'; c.lineJoin = 'round'; c.beginPath();
                            for (let x = 1; x <= width - 1; x += 0.5) {
                                let t = (x - 1) / (width - 2);
                                let y = height / 2 + 4 * amplitude * Math.sin(t * Math.PI * 4 - phase) * Math.sin(t * Math.PI);
                                if (x === 1) c.moveTo(x, y); else c.lineTo(x, y);
                            }
                            c.stroke();
                        }
                    }
                    Text { anchors.verticalCenter: parent.verticalCenter; width: Math.max(0, parent.width - 23); text: win.displaySong; opacity: Math.max(0, 1 - win.reveal * 2); color: '#ededed'; font.family: win.fontFor(text); font.pixelSize: win.fontSize(7); elide: Text.ElideRight; textFormat: Text.PlainText }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) { win.openSettings(); return; }
                        win.suppressHover = false;
                        win.pinned = true;
                        win.previewOpen = true;
                    }
                }
            }

            // The expanded title is centered across both columns, not the left player.
            Item {
                z: 1; x: 60; y: 0; width: Math.max(0,win.expandedWidth-120); height: 25
                clip: true; visible: win.reveal>0.60
                opacity: Math.max(0,Math.min(1,(win.reveal-0.60)/0.40))
                Text {
                    id: marqueeTitle
                    text: win.settingsOpen ? 'Settings' : win.displaySong
                    textFormat: Text.PlainText; font.family: win.fontFor(text); font.pixelSize: win.fontSize(9); font.bold: true; color: '#eeeeee'
                    anchors.verticalCenter: parent.verticalCenter
                    property real scrollX: 0
                    x: implicitWidth <= parent.width ? (parent.width-implicitWidth)/2 : (win.prefs.marquee ? scrollX : 0)
                    width: win.prefs.marquee ? implicitWidth : Math.min(implicitWidth,parent.width)
                    elide: Text.ElideRight
                    SequentialAnimation on scrollX {
                        running: win.expanded && win.visible && win.prefs.marquee && !win.settingsOpen && marqueeTitle.implicitWidth > marqueeTitle.parent.width
                        loops: Animation.Infinite
                        PauseAnimation { duration: 1000 }
                        NumberAnimation { from: 0; to: Math.min(0,marqueeTitle.parent.width-marqueeTitle.implicitWidth); duration: Math.max(900,Math.round((marqueeTitle.implicitWidth-marqueeTitle.parent.width)*28)); easing.type: Easing.Linear }
                        PauseAnimation { duration: 850 }
                        NumberAnimation { to: 0; duration: 300 }
                    }
                    onTextChanged: scrollX=0
                }
            }

            // Close sits on the same top row as the centered song title.
            ControlButton {
                z: 3
                x: win.expandedWidth - width - 6
                y: 2
                glyph: '×'
                visible: win.reveal > 0.60
                available: win.expanded && win.reveal > 0.94
                opacity: Math.max(0, Math.min(1, (win.reveal - 0.60) / 0.40))
                onActivated: win.closePanel()
            }

            Item {
                id: content
                // Keep the content at its final dimensions throughout the morph.
                // This avoids reflowing the title, art and lyric lines each frame.
                x: 9; y: 27 + 4 * (1 - win.reveal)
                width: win.expandedWidth - 18
                height: win.expandedHeight - 35
                visible: win.reveal > 0.001 && !win.settingsOpen
                enabled: win.expanded && win.reveal > 0.96
                opacity: Math.max(0, Math.min(1, (win.reveal - 0.60) / 0.40))
                property real leftWidth: Math.min(208, Math.floor(width * 0.47))

                Item {
                    id: media
                    width: content.leftWidth; height: parent.height
                    Rectangle {
                        id: artFrame
                        width: Math.min(62, media.width * 0.35); height: width; radius: 8; color: '#1e1e1e'; clip: true
                        anchors.verticalCenter: parent.verticalCenter
                        Text { anchors.centerIn: parent; text: '♪'; color: '#999999'; font.family: win.uiFont; font.pixelSize: win.fontSize(26); visible: !artwork.hasArt }
                        Artwork { id: artwork; anchors.fill: parent; source: win.player ? win.player.trackArtUrl : ''; crossfade: win.prefs.crossfade; extractColor: win.prefs.accent }
                        MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton
                            onWheel: wheel => {
                                if (!win.player || !win.player.canControl || !win.player.volumeSupported) return;
                                let delta=wheel.angleDelta.y || wheel.pixelDelta.y;
                                if (delta) win.player.volume=Math.max(0,Math.min(1,win.player.volume+(delta>0?0.05:-0.05)));
                                wheel.accepted=true;
                            }
                        }
                    }
                    Column {
                        x: artFrame.width + 7; width: media.width - x; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        Text { width: parent.width; text: win.player ? win.player.identity : ''; color: '#808080'; font.family: win.uiFont; font.pixelSize: win.fontSize(6); elide: Text.ElideRight; textFormat: Text.PlainText }
                        Text { width: parent.width; text: win.displaySong; color: '#f0f0f0'; font.bold: true; font.family: win.fontFor(text); font.pixelSize: win.fontSize(9); elide: Text.ElideRight; textFormat: Text.PlainText }
                        Text { width: parent.width; text: win.artist; color: '#a5a5a5'; font.family: win.fontFor(text); font.pixelSize: win.fontSize(7); elide: Text.ElideRight; textFormat: Text.PlainText }
                        Item {
                            id: seek
                            width: parent.width; height: 12
                            // Continuous wavy elapsed track; unplayed track stays straight.
                            Canvas {
                                anchors.fill: parent
                                property real fraction: win.duration > 0 ? Math.max(0, Math.min(1, win.position / win.duration)) : 0
                                property real phase: win.wavePhase
                        property color strokeAccent: win.accentColor
                        property real amplitude: win.waveAmplitude
                        onStrokeAccentChanged: requestPaint()
                        onAmplitudeChanged: requestPaint()
                                onFractionChanged: requestPaint()
                                onPhaseChanged: if (win.expanded) requestPaint()
                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                                onPaint: {
                                    let c = getContext('2d'); c.clearRect(0, 0, width, height);
                                    let left = 1.5, right = Math.max(left, width - 1.5), mid = height / 2;
                                    let end = left + (right - left) * fraction;
                                    c.lineCap = 'round'; c.lineJoin = 'round'; c.lineWidth = 2;
                                    c.strokeStyle = '#363636'; c.beginPath(); c.moveTo(left, mid); c.lineTo(right, mid); c.stroke();
                                    if (end <= left) return;
                                    c.strokeStyle = strokeAccent.toString(); c.beginPath();
                                    for (let x = left; x <= end; x += 0.5) {
                                        let envelope = Math.min(1, (x - left) / 4, (end - x) / 4);
                                        let y = mid + 2.6 * amplitude * Math.sin((x - left) * Math.PI / 9 - phase) * envelope;
                                        if (x === left) c.moveTo(x, y); else c.lineTo(x, y);
                                    }
                                    c.lineTo(end, mid); c.stroke();
                                    c.fillStyle = strokeAccent.toString(); c.beginPath(); c.arc(end, mid, 1.6, 0, Math.PI * 2); c.fill();
                                }
                            }
                            MouseArea { anchors.fill: parent; anchors.topMargin: -2; anchors.bottomMargin: -2; enabled: !!win.player && win.player.canSeek && win.player.positionSupported && win.duration > 0; cursorShape: Qt.PointingHandCursor; onClicked: mouse => { let target = Math.max(0, Math.min(1, mouse.x / width)) * win.duration; win.player.position = target; win.position = target; win.resumeLive(); } }
                        }
                        Item { width: parent.width; height: 9
                            Text { text: win.stamp(win.position); color: '#888888'; font.family: win.uiFont; font.pixelSize: win.fontSize(6) }
                            Text { anchors.right: parent.right; text: win.stamp(win.duration); color: '#888888'; font.family: win.uiFont; font.pixelSize: win.fontSize(6) }
                        }
                        Row {
                            spacing: 2; anchors.horizontalCenter: parent.horizontalCenter
                            ControlButton { glyph: '⏮'; available: !!win.player && win.player.canGoPrevious; onActivated: win.player.previous() }
                            ControlButton { glyph: win.playing ? 'Ⅱ' : '▶'; available: !!win.player && win.player.canTogglePlaying; onActivated: win.player.togglePlaying() }
                            ControlButton { glyph: '⏭'; available: !!win.player && win.player.canGoNext; onActivated: win.player.next() }
                        }
                    }
                }
                Rectangle { x: content.leftWidth + 6; height: parent.height; width: 1; color: Qt.rgba(1, 1, 1, 0.12) }
                Item {
                    id: right
                    x: content.leftWidth + 13; width: parent.width - x; height: parent.height
                    Flickable {
                        id: lines
                        y: 0; width: parent.width; height: parent.height
                        clip: true
                        opacity: win.instrumentalBreak && win.followLyrics ? 0 : 1
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                        contentWidth: width
                        contentHeight: lyricColumn.height
                        boundsBehavior: Flickable.StopAtBounds
                        flickableDirection: Flickable.VerticalFlick
                        property real lineHeight: 33
                        function followCurrent(immediate) {
                            if (!win.expanded || !win.synced || !win.followLyrics || win.lyrics.length === 0 || height <= 0) return;
                            let targetY = Math.max(0, Math.min(contentHeight - height, Math.max(0, win.lyricIndex) * lineHeight));
                            scrollAnimation.stop();
                            if (immediate) contentY = targetY;
                            else {
                                scrollAnimation.from = contentY;
                                scrollAnimation.to = targetY;
                                scrollAnimation.start();
                            }
                        }
                        onHeightChanged: followCurrent(true)
                        onContentHeightChanged: followCurrent(true)
                        onDragStarted: { scrollAnimation.stop(); win.pauseFollow(); }
                        onMovementEnded: { if (!win.followLyrics) resumeTimer.restart(); }
                        Connections {
                            target: win
                            function onLyricIndexChanged() { lines.followCurrent(false); }
                            function onLyricsChanged() { Qt.callLater(lines.followCurrent, true); }
                            function onExpandedChanged() {
                                if (win.expanded) Qt.callLater(lines.followCurrent, true);
                                else scrollAnimation.stop();
                            }
                        }
                        NumberAnimation {
                            id: scrollAnimation
                            target: lines; property: 'contentY'
                            duration: 220; easing.type: Easing.OutCubic
                        }
                        Column {
                            id: lyricColumn
                            width: lines.width
                            Item { width: 1; height: Math.max(0, (lines.height - lines.lineHeight) / 2) }
                            Repeater {
                                model: win.lyrics
                                Item {
                                    id: line
                                    required property int index
                                    required property var modelData
                                    width: lines.width; height: lines.lineHeight
                                    Text {
                                        anchors.fill: parent; anchors.leftMargin: 5; anchors.rightMargin: 9
                                        text: win.karaokeText(line.modelData, line.index === win.lyricIndex, line.index === win.lyricIndex ? win.lyricPosition : 0)
                                        textFormat: line.index === win.lyricIndex && win.prefs.karaoke && line.modelData.words && line.modelData.words.length ? Text.StyledText : Text.PlainText
                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                        wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                                        property bool tamilLine: /[\u0B80-\u0BFF]/.test(String(line.modelData.text || ""))
                                        font.family: win.fontFor(line.modelData.text); font.pixelSize: win.fontSize(tamilLine ? (line.index === win.lyricIndex ? 7 : 6) : (line.index === win.lyricIndex ? 10 : 7))
                                        font.bold: line.index === win.lyricIndex && !tamilLine
                                        color: !win.synced || line.index === win.lyricIndex ? '#f3f3f3' : '#777777'
                                        Behavior on color { ColorAnimation { duration: 240 } }
                                    }
                                    TapHandler {
                                        acceptedButtons: Qt.LeftButton
                                        enabled: win.synced && !!win.player && win.player.canSeek && win.player.positionSupported
                                        onTapped: win.seekTo(line.modelData.time + win.lyricDelay)
                                    }
                                }
                            }
                            Item { width: 1; height: Math.max(0, (lines.height - lines.lineHeight) / 2) }
                        }
                    }
                    // A sibling overlay gets wheel events before the Flickable's
                    // built-in wheel scrolling. Left presses remain available to lyric taps.
                    MouseArea {
                        id: lyricWheel
                        anchors.fill: lines
                        z: 1
                        acceptedButtons: Qt.RightButton
                        scrollGestureEnabled: true
                        enabled: win.lyrics.length > 0
                        property real shiftRemainder: 0
                        onClicked: win.setLyricDelay(0)
                        onWheel: wheel => {
                            let shifted = (wheel.modifiers & Qt.ShiftModifier) !== 0;
                            if (shifted && win.synced) {
                                // Shift-wheel may be reported on either axis. Prefer angle
                                // units (120 per detent); use pixels for smooth gestures.
                                let angle = wheel.angleDelta.y || wheel.angleDelta.x;
                                let pixels = wheel.pixelDelta.y || wheel.pixelDelta.x;
                                let amount = angle ? angle / 120 : pixels / 30;
                                if (amount) {
                                    if (shiftRemainder * amount < 0) shiftRemainder = 0;
                                    shiftRemainder += amount;
                                    let steps = Math.trunc(shiftRemainder);
                                    if (steps) {
                                        shiftRemainder -= steps;
                                        scrollAnimation.stop();
                                        lines.cancelFlick();
                                        win.setLyricDelay(win.lyricDelay + steps * 0.5);
                                    }
                                }
                                wheel.accepted = true;
                                return;
                            }
                            shiftRemainder = 0;
                            let dy = wheel.pixelDelta.y || wheel.angleDelta.y / 120 * lines.lineHeight;
                            if (!dy) { wheel.accepted = false; return; }
                            scrollAnimation.stop();
                            lines.cancelFlick();
                            win.pauseFollow();
                            lines.contentY = Math.max(0, Math.min(Math.max(0, lines.contentHeight - lines.height), lines.contentY - dy));
                            wheel.accepted = true;
                        }
                    }
                    Text { z: 2; anchors.top: parent.top; anchors.right: parent.right; text: win.currentVariant ? 'Untimed · '+win.currentVariant.source : ''; visible: !!win.currentVariant && !win.synced; color:'#858585'; font.family:win.uiFont; font.pixelSize:win.fontSize(6) }
                    Rectangle {
                        z: 3
                        anchors.top: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                        width: syncText.implicitWidth + 10; height: 15; radius: 4
                        color: '#242424'; visible: win.showSyncNotice
                        Text {
                            id: syncText; anchors.centerIn: parent
                            text: 'Sync ' + (win.lyricDelay > 0 ? '+' : '') + win.lyricDelay.toFixed(1) + 's'
                            font.family: win.uiFont; font.pixelSize: win.fontSize(7); color: '#eeeeee'
                        }
                    }
                    Rectangle {
                        anchors.right: lines.right; y: lines.y + (lines.contentHeight > lines.height ? lines.contentY / lines.contentHeight * lines.height : 0)
                        width: 2; radius: 1; color: '#505050'
                        height: lines.contentHeight > 0 ? Math.max(8, lines.height * lines.height / lines.contentHeight) : 0
                        visible: win.lyrics.length > 0 && lines.contentHeight > lines.height
                    }
                    Canvas {
                        anchors.centerIn: parent; width: 62; height: 20
                        visible: win.instrumentalBreak && win.followLyrics
                        property real phase: win.wavePhase
                        property real level: win.waveAmplitude
                        property color tint: win.accentColor
                        onPhaseChanged: if (visible) requestPaint()
                        onLevelChanged: if (visible) requestPaint()
                        onTintChanged: if (visible) requestPaint()
                        onVisibleChanged: if (visible) requestPaint()
                        onPaint: {
                            let c=getContext('2d'); c.clearRect(0,0,width,height); c.strokeStyle=tint.toString(); c.lineWidth=1.5; c.lineCap='round'; c.beginPath();
                            for(let x=1;x<width;x+=0.5){let y=height/2+5*level*Math.sin(x/5-phase)*Math.sin(Math.PI*x/width); if(x===1)c.moveTo(x,y);else c.lineTo(x,y);} c.stroke();
                        }
                    }
                    Text {
                        anchors.centerIn: lines; width: lines.width - 8; visible: win.lyrics.length === 0 && !win.instrumental
                        text: fetcher.running ? 'Finding lyrics…' : (win.instrumental ? '♪  Instrumental  ♪' : (win.duration <= 0 ? 'Lyrics unavailable for live media' : 'No reliable lyrics available'))
                        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: '#888888'; font.family: win.uiFont; font.pixelSize: win.fontSize(8)
                    }
                }
            }
            SettingsPanel {
                x: 9; y: 27; width: win.expandedWidth-18; height: win.expandedHeight-35
                visible: win.settingsOpen && win.reveal>0.7
                host: win
            }
        }
    }
}
