import QtQuick
Item {
    id: root
    property url source: ""
    property bool crossfade: true
    property bool extractColor: true
    property color accent: '#d6d6d6'
    property bool front: false
    property bool initialized: false
    property bool hasArt: false
    function load() {
        if (!initialized) return;
        if (!String(source)) { hasArt=false; a.source = ""; b.source = ""; accent = "#d6d6d6"; return; }
        let target = front ? a : b;
        if (String(target.source) === String(source) && target.status === Image.Ready) {
            front = !front; return;
        }
        target.source = source;
    }
    onSourceChanged: load()
    onExtractColorChanged: if (initialized && extractColor && String(source)) sample.updateSource(source)
    Component.onCompleted: { initialized = true; load(); }
    function ready(image) {
        if (!initialized || String(image.source) !== String(source)) return;
        if (image.status === Image.Ready) {
            hasArt=true; front = image === b;
            if (extractColor) sample.updateSource(image.source);
        } else if (image.status === Image.Error || image.status === Image.Null) { hasArt=false; accent='#d6d6d6'; }
    }
    Image {
        id: a; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
        opacity: root.hasArt && !root.front && status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: root.crossfade ? 320 : 0 } }
        onStatusChanged: root.ready(a)
    }
    Image {
        id: b; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
        opacity: root.hasArt && root.front && status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: root.crossfade ? 320 : 0 } }
        onStatusChanged: root.ready(b)
    }
    Canvas {
        id: sample; width: 16; height: 16; opacity: 0.001
        property url loaded: ''
        function updateSource(url) {
            if (String(loaded) !== String(url)) { if (String(loaded)) unloadImage(loaded); loaded = url; }
            if (!String(url)) return;
            if (isImageLoaded(url)) requestPaint(); else loadImage(url);
        }
        onImageLoaded: requestPaint()
        onPaint: {
            if (!String(loaded) || !isImageLoaded(loaded)) return;
            try {
                let c=getContext('2d'); c.clearRect(0,0,width,height); c.drawImage(loaded,0,0,width,height);
                let d=c.getImageData(0,0,width,height).data, r=0,g=0,b=0,total=0;
                for(let i=0;i<d.length;i+=4) {
                    let hi=Math.max(d[i],d[i+1],d[i+2]),lo=Math.min(d[i],d[i+1],d[i+2]);
                    let w=(hi-lo)/255; if(hi<45 || hi>250 && w<0.1 || d[i+3]<128) continue;
                    r+=d[i]*w;g+=d[i+1]*w;b+=d[i+2]*w;total+=w;
                }
                if(total>0.01) root.accent=Qt.rgba(0.28+0.72*r/total/255,0.28+0.72*g/total/255,0.28+0.72*b/total/255,1);
                else root.accent='#d6d6d6';
            } catch(e) { root.accent='#d6d6d6'; }
        }
    }
}
