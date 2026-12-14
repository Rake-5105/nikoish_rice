pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root
    required property var host
    component SettingRow: Rectangle {
        id: row
        property string caption: ''
        property string value: ''
        property bool available: true
        signal activated()
        width: parent.width; height: 22; radius: 5
        color: mouse.containsMouse && available ? '#252525' : '#111111'
        opacity: available ? 1 : 0.5
        Text { x: 6; anchors.verticalCenter: parent.verticalCenter; width: parent.width*0.57-8; elide: Text.ElideRight; text: row.caption; color:'#d6d6d6'; font.family: root.host.fontFor(text); font.pixelSize: 9; textFormat: Text.PlainText }
        Text { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: parent.width*0.43-8; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; text: row.value; color:'#b1b1b1'; font.family:root.host.fontFor(text); font.pixelSize:9; textFormat:Text.PlainText }
        MouseArea { id: mouse; anchors.fill:parent; enabled:row.available; hoverEnabled:true; cursorShape:Qt.PointingHandCursor; onClicked:row.activated() }
    }
    function toggle(k) { host.setPref(k,!host.prefs[k]); }
    function cycle(k,values) { host.setPref(k,values[(values.indexOf(host.prefs[k])+1)%values.length]); }
    Flickable {
        id: scroll
        anchors.fill:parent; clip:true; contentWidth:width; contentHeight:entries.height; boundsBehavior:Flickable.StopAtBounds
        Column {
            id: entries; width: scroll.width; spacing: 3
            SettingRow { caption:'‹ Back to player'; value:'Return'; onActivated:root.host.settingsOpen=false }
            SettingRow { caption:'Media source'; value:root.host.player ? root.host.player.identity : 'None'; available:root.host.allPlayers.length>1; onActivated:root.host.nextSource() }
            SettingRow { caption:'Automatic source'; value:root.host.chosenPlayer ? 'Use auto' : 'Auto'; onActivated:root.host.chosenPlayer=null }
            SettingRow { caption:'Lyrics language'; value:root.host.currentVariant ? root.host.currentVariant.language : 'Unavailable'; available:root.host.variants.length>1; onActivated:root.host.cycleLanguage() }
            SettingRow { caption:'Delay lyrics +0.5s'; value:root.host.lyricDelay.toFixed(1)+'s'; available:root.host.synced; onActivated:root.host.setLyricDelay(root.host.lyricDelay+0.5) }
            SettingRow { caption:'Advance lyrics −0.5s'; value:root.host.lyricDelay.toFixed(1)+'s'; available:root.host.synced; onActivated:root.host.setLyricDelay(root.host.lyricDelay-0.5) }
            SettingRow { caption:'Reset lyrics timing'; value:'0.0s'; available:root.host.synced; onActivated:root.host.setLyricDelay(0) }
            SettingRow { caption:'Lyrics provider'; value:root.host.currentVariant ? root.host.currentVariant.source : 'None'; available:false }
            SettingRow { caption:'Playback speed −'; value:root.host.player ? Number(root.host.player.rate).toFixed(2)+'×' : '—'; available:!!root.host.player && root.host.player.canControl && root.host.player.maxRate>root.host.player.minRate; onActivated:root.host.rateStep(-0.25) }
            SettingRow { caption:'Playback speed +'; value:root.host.player ? Number(root.host.player.rate).toFixed(2)+'×' : '—'; available:!!root.host.player && root.host.player.canControl && root.host.player.maxRate>root.host.player.minRate; onActivated:root.host.rateStep(0.25) }
            SettingRow { caption:'Album accent'; value:root.host.prefs.accent?'On':'Off'; onActivated:root.toggle('accent') }
            SettingRow { caption:'Fixed accent color'; value:root.host.prefs.color; onActivated:{ root.host.setPref('accent',false); root.cycle('color',['#d6d6d6','#91d5a8','#93baf6','#e7bd85','#d5a8e7']); } }
            SettingRow { caption:'Audio-reactive waveform'; value:root.host.prefs.reactive?'On':'Off'; onActivated:root.toggle('reactive') }
            SettingRow { caption:'Artwork crossfade'; value:root.host.prefs.crossfade?'On':'Off'; onActivated:root.toggle('crossfade') }
            SettingRow { caption:'Word-timed karaoke'; value:root.host.prefs.karaoke?'On':'Off'; onActivated:root.toggle('karaoke') }
            SettingRow { caption:'Long title scrolling'; value:root.host.prefs.marquee?'On':'Off'; onActivated:root.toggle('marquee') }
            SettingRow { caption:'Hide in fullscreen'; value:root.host.prefs.fullscreen?'On':'Off'; onActivated:root.toggle('fullscreen') }
            SettingRow { caption:'Offline lyric cache'; value:root.host.prefs.cache?'On':'Off'; onActivated:root.toggle('cache') }
            SettingRow { caption:'External plain-lyrics fallback'; value:root.host.prefs.fallback?'On':'Off'; onActivated:root.toggle('fallback') }
            SettingRow { caption:'Font size adjustment'; value:(root.host.prefs.fontDelta>0?'+':'')+root.host.prefs.fontDelta+' px'; onActivated:root.cycle('fontDelta',[0,1,2,-1]) }
            SettingRow { caption:'Font family'; value:root.host.uiFont; onActivated:root.cycle('font',['JetBrainsMono Nerd Font Mono','monospace','sans-serif']) }
            SettingRow { caption:'Panel width'; value:root.host.prefs.width+' px'; onActivated:root.cycle('width',[460,490,520,430]) }
            SettingRow { caption:'Panel height'; value:root.host.prefs.height+' px'; onActivated:root.cycle('height',[158,175,190,210]) }
            SettingRow { caption:'Expand animation'; value:root.host.prefs.animation+' ms'; onActivated:root.cycle('animation',[520,380,650,250]) }
            SettingRow { caption:'Refresh current lyrics'; value:'Reload'; onActivated:root.host.refreshLyrics() }
        }
    }
    Rectangle { anchors.right:parent.right; width:2; radius:1; color:'#626262'; height:Math.max(8,scroll.height*scroll.height/Math.max(1,scroll.contentHeight)); y:scroll.contentY/Math.max(1,scroll.contentHeight)*scroll.height; visible:scroll.contentHeight>scroll.height }
}
