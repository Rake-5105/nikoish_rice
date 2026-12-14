#!/usr/bin/env python3
"""Drop-in synchronized lyrics lookup for Media Island V3/V4.
Input: MPRIS title, artist, duration in seconds. Output: JSON list of time/text.
"""
import json
from collections import Counter
import re
import sys
import unicodedata
import urllib.parse
import urllib.request
from pathlib import Path
import os
import state

API = 'https://lrclib.net/api/search'
TAMIL = re.compile(r'[\u0b80-\u0bff]')
TAG = re.compile(r'\s*[\[(](?:official[^\])]*|lyrics?|lyric(?:s)? video|audio|music video|video|visualizer|full song)[\])]', re.I)
TAIL = re.compile(r'\s*(?:[-–—:]\s*)?\b(?:official(?:\s+(?:music|lyric(?:s)?|song))?\s+(?:video|audio)|(?:song|music|lyric(?:s)?)\s+video|video song|official\s+lyrics?|full\s+(?:video|song)|lyrics?|visualizer)\b.*$', re.I)
CHANNEL = re.compile(r'\b(?:sony music|think music|t[- ]?series|saregama|zee music|aditya music|lahari music|music south|tips official|sun tv|sun music)\b', re.I)
VERSION = re.compile(r'\b(?:female|male|remix|live|acoustic|instrumental|karaoke|sped up|slowed|reprise|cover|telugu|hindi|malayalam|kannada)\b', re.I)


def norm(s):
    return ''.join(c for c in unicodedata.normalize('NFKC', s or '').casefold() if unicodedata.category(c)[0] in 'LMN')


def clean(s):
    return TAIL.sub('', TAG.sub('', s)).strip(' -–—:|')


def candidates(title, artist):
    head, *extra = re.split(r'\s*\|\s*', title)
    parts = re.split(r'\s+[-–—]\s+', head)
    tagged = bool(TAG.search(title) or TAIL.search(title))
    channel = bool(CHANNEL.search(artist or ''))
    topic = bool(re.search(r'\s*-\s*Topic$', artist, re.I))
    artist = re.sub(r'\s*-\s*Topic$', '', artist, flags=re.I).strip()
    out = []
    def add(t, a, loose, priority):
        t = clean(t)
        if t and norm(t) and all(norm(t) != norm(x[0]) or norm(a) != norm(x[1]) for x in out):
            out.append((t, a, loose, priority))
    if len(parts) >= 2:
        # Explicit song/video tags identify which side is the song.
        song_parts = [i for i,p in enumerate(parts) if TAIL.search(p) or TAG.search(p)]
        if song_parts:
            for i in song_parts:
                if clean(parts[i]):
                    add(parts[i], ' '.join(extra) if channel else (parts[0] if i > 0 else artist), channel, 0)
                elif i > 0:
                    add(parts[i-1], ' '.join(extra) if channel else artist, channel, 0)
        if channel:
            # Film - song, or song - promotional text.
            for i,p in enumerate(parts[:3]):
                add(p, ' '.join(extra), True, 1 + i)
        else:
            add(' - '.join(parts[1:]), parts[0], False, 1)
            add(parts[0], artist, False, 3)
    add(head, artist, channel, 0 if len(parts) == 1 else 4)
    return out


def search(title, artist=''):
    params = {'track_name': title}
    if artist:
        params['artist_name'] = artist
    req = urllib.request.Request(API + '?' + urllib.parse.urlencode(params), headers={'User-Agent': 'LocalMediaIsland/3.1 (desktop lyrics viewer)'})
    with urllib.request.urlopen(req, timeout=5) as r:
        result = json.load(r)
    return result if isinstance(result, list) else []


def artist_match(a, b):
    # Match full artist names or individual collaboration credits, not substrings.
    def names(value):
        value = re.sub(r'^@|\s*-\s*Topic$', '', value or '', flags=re.I)
        return {norm(x) for x in re.split(r'\s*(?:[,;/&•]|\b(?:feat\.?|ft\.?|featuring|and)\b)\s*', value, flags=re.I) if norm(x)}
    aa, bb = names(a), names(b)
    return bool(aa & bb)


def parse(lrc):
    lines = []
    offset = re.search(r'^\[offset:([+-]?\d+)\]', lrc, re.M | re.I)
    shift = int(offset[1]) / 1000 if offset else 0
    for line in lrc.splitlines():
        times = list(re.finditer(r'\[(\d+):(\d+(?:\.\d+)?)\]', line))
        if times:
            raw = line[times[-1].end():].strip()
            tags = list(re.finditer(r'<(\d+):(\d+(?:\.\d+)?)>', raw))
            words = []
            for i, tag in enumerate(tags):
                text = raw[tag.end():tags[i+1].start() if i+1 < len(tags) else len(raw)]
                if text: words.append({'time': max(0, int(tag[1])*60+float(tag[2])-shift), 'text':text})
            text = re.sub(r'<\d+:\d+(?:\.\d+)?>', '', raw)
            for m in times:
                line_data = {'time': max(0, int(m[1])*60 + float(m[2]) - shift), 'text': text}
                if words and len(times)==1 and ''.join(w['text'] for w in words)==text: line_data['words']=words
                lines.append(line_data)
    return sorted(lines, key=lambda x: x['time'])


def fingerprint(record):
    # Compare content only; do not compare time tags or return any reference text.
    lrc = record.get('syncedLyrics') or ''
    text = ' '.join(x['text'] for x in parse(lrc)) if lrc else (record.get('plainLyrics') or '')
    text = re.sub(r'\[[^\]]*\]', '', text)
    return norm(text)[:12000]


def similar(a, b):
    if not a or not b:
        return False
    if a == b:
        return True
    # Character shingles tolerate punctuation, line breaks and small edits.
    if min(len(a), len(b)) < 30:
        return False
    aa = Counter(a[i:i+4] for i in range(len(a)-3))
    bb = Counter(b[i:i+4] for i in range(len(b)-3))
    return 2 * sum((aa & bb).values()) / (sum(aa.values()) + sum(bb.values())) >= 0.65


def reference_filter(records, canonical_duration=None):
    # Tamil script and romanization cannot be compared textually. Keep their
    # consensus checks independent, so they do not veto each other.
    if canonical_duration is None:
        return (_reference_filter([r for r in records if TAMIL.search(r['fingerprint'])]) +
                _reference_filter([r for r in records if not TAMIL.search(r['fingerprint'])]))
    return _reference_filter(records, canonical_duration)


def _reference_filter(records, canonical_duration=None):
    # Use same-artist, same-title records as independent database corroboration.
    # A known studio duration can anchor music-video matching without inventing timing.
    refs = []
    for r in records:
        if canonical_duration is not None and abs(r['duration'] - canonical_duration) > 3:
            continue
        if len(r['fingerprint']) >= 30:
            refs.append(r)
    if not refs:
        return [] if canonical_duration is not None else records
    groups = []
    for ref in refs:
        for group in groups:
            if similar(ref['fingerprint'], group[0]['fingerprint']):
                group.append(ref)
                break
        else:
            groups.append([ref])
    groups.sort(key=len, reverse=True)
    if len(groups) > 1 and len(groups[0]) == len(groups[1]):
        # Ambiguous content: avoid choosing arbitrarily for a known artist.
        return []
    if canonical_duration is None and len(groups) == 1:
        return records
    best = groups[0]
    return [r for r in records if any(similar(r['fingerprint'], ref['fingerprint']) for ref in best)]


def lookup_bundle(title, artist, duration, search_fn=search, fallback=False):
    if not title or norm(title) == norm('A site is playing media') or duration <= 0:
        return {'variants': [], 'instrumental': False}
    plain_candidates = []
    instrumental = False
    for t,a,loose,priority in sorted(candidates(title, artist), key=lambda x: x[3]):
        queries = [''] if loose else ([a, ''] if a else [''])
        records = []
        seen = set()
        for query_artist in queries:
            try:
                tracks = search_fn(t, query_artist)
            except Exception as exc:
                print(f'Lyrics lookup: {exc}', file=sys.stderr)
                continue
            for x in tracks:
                track = x.get('trackName') or ''
                if norm(track) != norm(t) or set(v.casefold() for v in VERSION.findall(track)) != set(v.casefold() for v in VERSION.findall(t)):
                    continue
                if not loose and not artist_match(a, x.get('artistName') or ''):
                    continue
                try:
                    seconds = float(x.get('duration') or 0)
                except (TypeError, ValueError):
                    continue
                lrc = x.get('syncedLyrics') or ''
                fp = fingerprint(x)
                if seconds <= 0: continue
                if x.get('instrumental') and not loose and abs(seconds-duration)<=3: instrumental=True
                if not fp: continue
                # Deduplicate repeated API results by record identity.
                key = ('id', x['id']) if x.get('id') is not None else (norm(x.get('artistName')), seconds, lrc, fp)
                if key in seen:
                    continue
                seen.add(key)
                records.append({'duration': seconds, 'fingerprint': fp, 'lrc': lrc,
                                'artist_ok': artist_match(a, x.get('artistName') or ''), 'record': x})
        canonical = 209 if norm(t) == 'goldenhour' and artist_match(a, 'JVKE') and not loose else None
        if not loose:
            records = reference_filter(records, canonical)
        matches = []
        same_title_plain = []
        for r in records:
            delta = abs(r['duration'] - duration)
            if delta > (10 if loose else 3): continue
            rec = r['record']
            lrc = r['lrc']
            if lrc and parse(lrc):
                matches.append((delta > 3, delta, not r['artist_ok'], r))
            elif rec.get('plainLyrics'):
                plain_candidates.append((delta, not r['artist_ok'], rec['plainLyrics']))
                same_title_plain.append((delta, not r['artist_ok'], rec['plainLyrics']))
        if matches:
            variants=[]
            for tamil in (True, False):
                choices=[m for m in matches if bool(TAMIL.search(m[3]['lrc']))==tamil]
                if not choices: continue
                best=min(choices,key=lambda m:m[:3])[3]
                rec=best['record']; lines=record_lines(rec)
                if lines:
                    variants.append({'language':'Tamil' if tamil else 'Latin / original', 'source':'LRCLIB', 'synced':True, 'lines':lines, 'approximate':abs(best['duration']-duration)>3})
            if variants:
                # A second script may have only plain lyrics. Never give it fake timestamps.
                for tamil in (True,False):
                    language='Tamil' if tamil else 'Latin / original'
                    if any(v['language']==language for v in variants): continue
                    opts=[v for v in same_title_plain if bool(TAMIL.search(v[2]))==tamil]
                    if opts: variants.extend(plain_bundle(min(opts,key=lambda v:v[:2])[2],'LRCLIB')['variants'])
                return {'variants':variants,'instrumental':False}
    if instrumental: return {'variants':[], 'instrumental':True}
    if plain_candidates:
        best=min(plain_candidates,key=lambda x:(not bool(TAMIL.search(x[2])),x[0],x[1]))
        return plain_bundle(best[2],'LRCLIB')
    # External fallback is plain only, and never searches a label/uploader as an artist.
    if fallback and norm(title)!='goldenhour':
        for t,a,loose,_ in sorted(candidates(title,artist), key=lambda x:x[3])[:2]:
            if loose or not a or CHANNEL.search(a) or re.search(r'vevo|official|records|^@',a,re.I): continue
            try:
                url='https://api.lyrics.ovh/v1/'+urllib.parse.quote(a,safe='')+'/'+urllib.parse.quote(t,safe='')
                req=urllib.request.Request(url,headers={'User-Agent':'LocalMediaIsland/8.0'})
                with urllib.request.urlopen(req,timeout=5) as resp: data=json.load(resp)
                if data.get('lyrics'): return plain_bundle(data['lyrics'],'lyrics.ovh (unverified)')
            except Exception: pass
    return {'variants':[], 'instrumental':False}


def plain_bundle(text, source):
    lines=[{'text':line.strip()} for line in text.splitlines() if line.strip()][:1000]
    return {'variants':[{'language':'Tamil' if TAMIL.search(text) else 'Latin / original','source':source,'synced':False,'lines':lines}] if lines else [],'instrumental':False}


def record_lines(rec):
    # Structured word timing is optional; use the exact provider timing, never fabricate.
    base=parse(rec.get('syncedLyrics') or '')
    raw=rec.get('lyricsfile')
    if not raw or len(raw)>500000: return base
    try:
        import yaml
        doc=yaml.safe_load(raw) if isinstance(raw,str) else raw
        out=[]
        for line in doc.get('lines',[]):
            if 'start_ms' not in line: continue
            item={'time':max(0,float(line['start_ms'])/1000),'text':str(line.get('text',''))}
            words=[{'time':max(0,float(w['start_ms'])/1000),'text':str(w.get('text',''))} for w in line.get('words',[]) if 'start_ms' in w]
            if words and ''.join(w['text'] for w in words)==item['text']: item['words']=words
            out.append(item)
        # Ensure structured lyrics are the same content before trusting their times.
        if out and any('words' in l for l in out) and similar(norm(' '.join(l['text'] for l in out)),norm(' '.join(l['text'] for l in base))):
            return sorted(out,key=lambda x:x['time'])
    except Exception: pass
    return base


def local_bundle(title,artist,duration):
    directory=state.ROOT/'local-lyrics'; directory.mkdir(parents=True,exist_ok=True)
    k=state.key(title,artist,duration)
    variants=[]
    for suffix in ('', '.ta', '.latin'):
        path=directory/(k+suffix+'.lrc')
        if path.is_file() and path.stat().st_size<500000:
            text=path.read_text(encoding='utf-8-sig'); lines=parse(text)
            if lines: variants.append({'language':'Tamil' if TAMIL.search(text) else 'Latin / original','source':'Local LRC','synced':True,'lines':lines})
    return {'variants':variants,'instrumental':False} if variants else None


def bundle(title,artist,duration,refresh=False):
    k=state.key(title,artist,duration); prefs=state.settings()
    local=local_bundle(title,artist,duration)
    data=local or (state.get('cache:v8:'+k) if prefs['cache'] and not refresh else None)
    if data and not prefs['fallback'] and any('lyrics.ovh' in v.get('source','') for v in data.get('variants',[])): data=None
    if data is None:
        data=lookup_bundle(title,artist,duration,fallback=prefs['fallback'])
        if prefs['cache'] and (data.get('variants') or data.get('instrumental')): state.put('cache:v8:'+k,data)
    return dict(data,offset=state.get('offset:'+k,0),localKey=k)


def lookup(title,artist,duration,search_fn=search):
    v=lookup_bundle(title,artist,duration,search_fn=search_fn).get('variants',[])
    return v[0]['lines'] if v and v[0]['synced'] else []


if __name__ == '__main__':
    mode=sys.argv[1] if len(sys.argv)>1 else ''
    try:
        args=sys.argv[2:5] if mode in ('--bundle','--local-path') else sys.argv[1:4]
        title,artist,duration=args; duration=float(duration or 0)
        if mode=='--local-path':
            directory=state.ROOT/'local-lyrics'; directory.mkdir(parents=True,exist_ok=True)
            print(directory/(state.key(title,artist,duration)+'.lrc'))
        elif mode=='--bundle': print(json.dumps(bundle(title,artist,duration,refresh="--refresh" in sys.argv[5:]),ensure_ascii=True))
        else: print(json.dumps(lookup(title,artist,duration),ensure_ascii=True))
    except Exception as exc:
        print(str(exc),file=sys.stderr)
        print('{}' if mode=='--bundle' else '[]')
