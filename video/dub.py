"""Optional offline Mandarin voice guide. Windows, Python 3 and pywin32.
Only local WAVs are written. No voice model or private data is copied.
"""
from pathlib import Path
import json
import wave
import win32com.client

out = Path('.local/oss-video/voice').resolve()
out.mkdir(parents=True, exist_ok=True)
scenes = json.loads(Path(__file__).with_name('scenes.json').read_text(encoding='utf-8'))
speaker = win32com.client.Dispatch('SAPI.SpVoice')
speaker.Voice = next(v for v in speaker.GetVoices() if 'Huihui' in v.GetDescription())
speaker.Rate = 2
for title, _, script, seconds in scenes:
    path = out / (title+'.wav')
    stream = win32com.client.Dispatch('SAPI.SpFileStream')
    stream.Format.Type = 22  # 22.05 kHz mono PCM
    stream.Open(str(path), 3, False)
    speaker.AudioOutputStream = stream
    speaker.Speak(script, 0)
    stream.Close()
    with wave.open(str(path)) as w:
        ms = w.getnframes() / w.getframerate()
    print(f'{title:>14}  {ms:.2f} / {seconds:.2f} s')
