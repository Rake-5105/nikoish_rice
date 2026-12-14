"""Network-free tests using invented lyrics and isolated local state."""
import os, tempfile, unittest
from pathlib import Path
from unittest.mock import patch
import lyrics, state

LONG = 'One invented sentence for checking the lyric engine safely'
TAMIL = 'இது சோதனைக்கான கற்பனை வரி மட்டுமே'

def record(title='Test Track', artist='Test Artist', duration=180, text=LONG, id=1, plain=False, **kw):
    return dict(id=id, trackName=title, artistName=artist, duration=duration, plainLyrics=text,
                syncedLyrics=None if plain else '[00:02.00]'+text+'\n[00:05.00]Second example line', **kw)

def search_for(*records):
    return lambda title, artist='': list(records)

class TestLyrics(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory(); self.old=state.ROOT; state.ROOT=Path(self.tmp.name)
    def tearDown(self):
        state.ROOT=self.old; self.tmp.cleanup()
    def test_offset(self):
        self.assertEqual(lyrics.parse('[offset:500]\n[00:03.00][00:05.00]sample'),[{'time':2.5,'text':'sample'},{'time':4.5,'text':'sample'}])
    def test_enhanced_lrc(self):
        line=lyrics.parse('[00:02.00]<00:02.00>test <00:02.50>line')[0]
        self.assertEqual(line['text'],'test line'); self.assertEqual(line['words'][1]['time'],2.5)
    def test_exact_artist(self):
        result=lyrics.lookup_bundle('Test Track','Test Artist',180,search_for(record()))
        self.assertTrue(result['variants'][0]['synced'])
    def test_wrong_artist_rejected(self):
        self.assertFalse(lyrics.lookup_bundle('Test Track','Test Artist',180,search_for(record(artist='Someone Else')))['variants'])
    def test_wrong_duration_rejected(self):
        self.assertFalse(lyrics.lookup_bundle('Test Track','Test Artist',180,search_for(record(duration=210)))['variants'])
    def test_tamil_variants(self):
        rs=search_for(record(text=LONG),record(text=TAMIL,id=2))
        result=lyrics.lookup_bundle('Test Track','Test Artist',180,rs)
        self.assertEqual([v['language'] for v in result['variants']],['Tamil','Latin / original'])
    def test_label_video(self):
        result=lyrics.lookup_bundle('LEO - Naa Ready Song Video | Anirudh Ravichander','Sony Music South',261,search_for(record(title='Naa Ready',artist='Anirudh Ravichander',duration=255,text=TAMIL)))
        self.assertTrue(result['variants'][0]['approximate'])
    def test_plain_not_timed(self):
        result=lyrics.lookup_bundle('Test Track','Test Artist',180,search_for(record(plain=True)))
        self.assertFalse(result['variants'][0]['synced']); self.assertNotIn('time',result['variants'][0]['lines'][0])
    def test_instrumental(self):
        r=record(text='',plain=True,instrumental=True)
        self.assertTrue(lyrics.lookup_bundle('Test Track','Test Artist',180,search_for(r))['instrumental'])
    def test_conflicting_reference(self):
        other='A completely unrelated set of fictional words with no common text whatsoever'
        result=lyrics.lookup_bundle('Test Track','Test Artist',180,search_for(record(),record(id=2,text=other)))
        self.assertFalse(result['variants'])
    def test_state_and_cache(self):
        k=state.key('Test Track','Test Artist',180)
        state.put('offset:'+k,1.5); state.put('setting:accent',False)
        data={'variants':[{'language':'Latin / original','source':'LRCLIB','synced':True,'lines':[{'time':1,'text':'sample'}]}],'instrumental':False}
        with patch.object(lyrics,'lookup_bundle',return_value=data) as fetch:
            result=lyrics.bundle('Test Track','Test Artist',180); self.assertEqual(result['offset'],1.5)
            self.assertEqual(lyrics.bundle('Test Track','Test Artist',180),result); self.assertEqual(fetch.call_count,1)
            lyrics.bundle('Test Track','Test Artist',180,refresh=True); self.assertEqual(fetch.call_count,2)
        self.assertFalse(state.settings()['accent'])
    def test_local_overrides_cache(self):
        k=state.key('Test Track','Test Artist',180); d=state.ROOT/'local-lyrics'; d.mkdir()
        (d/(k+'.lrc')).write_text('[00:01.00]local test',encoding='utf-8')
        with patch.object(lyrics,'lookup_bundle') as fetch:
            self.assertEqual(lyrics.bundle('Test Track','Test Artist',180)['variants'][0]['source'],'Local LRC'); fetch.assert_not_called()
    def test_word_yaml(self):
        # Same content as LRC, with actual provider word start times.
        r={'syncedLyrics':'[00:02.00]test line','lyricsfile':'lines:\n- text: test line\n  start_ms: 2000\n  words:\n  - text: "test "\n    start_ms: 2000\n  - text: line\n    start_ms: 2500\n'}
        self.assertEqual(lyrics.record_lines(r)[0]['words'][1]['time'],2.5)

if __name__=='__main__': unittest.main(verbosity=2)
