"""One-off: design a reference voice for each woman with Qwen3-TTS VoiceDesign (LastBastion's venv-qwen).
    python voice/design_voices.py seed=1 seed=2 ... [names]   -> voice/cand/<id>_s<seed>.wav; the chosen ones go to voice/refs/<id>.wav
"""
import os, sys, torch, soundfile as sf
from qwen_tts import Qwen3TTSModel
MODELS = r"F:\LastBastion\last-bastion\scripts\audio\.cache\models"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cand")
VOICES = {
 "marisol": ("A 27 year old Colombian woman speaking English with a clear Spanish accent. Warm, bright mezzo voice with a smile in it, playful, flirtatious and confident, lively rhythm, a hint of laughter, close to the microphone.",
   "Ay, look at you, all dressed up for the beach! Come here, I will teach you to surf. And if you fall... well, I promise to catch you. Maybe."),
 "freya": ("A 31 year old Swedish woman, a scientist, speaking English with a soft Scandinavian accent. Gentle, clear, intelligent alto voice, dry humour, a little shy, thoughtful and tender, intimate and quiet.",
   "I should warn you, I talk about octopuses when I'm nervous. They have three hearts, you know. Right now I would settle for having just one that behaves."),
 "scarlett": ("A 29 year old British woman, a rock singer from London. Low, husky, smoky contralto voice with a slight rasp, slow, teasing, seductive and self-assured, speaking close to the microphone.",
   "Well, well. You walked all the way out here just to say hello? Careful, darling. I'm a terrible influence, and you look like you're counting on it."),
 "naomi": ("A 30 year old woman from Martinique speaking English with a French accent. Velvety, warm, sensual low voice, unhurried and elegant, amused, breathy at the ends of phrases, intimate.",
   "Don't move. The light is on your face just now, and it is doing something wonderful. There. You see? You are beautiful when you forget that someone is watching."),
 "isadora": ("A 34 year old Italian woman, elegant owner of a luxury villa, speaking English with a refined Italian accent. Deep, silky, mature voice, slow and composed, mysterious and seductive, with quiet authority.",
   "Welcome to my island. Here we have only one rule, tesoro: nobody leaves with a heart as quiet as the one they came with. Shall I show you to your room?"),
 "lucia": ("An 89 year old Italian woman speaking English with an Italian accent. Old, slightly cracked, warm and tender voice, wry and amused, slow, clear-minded, full of life, a smile and a sigh behind the words, close to the microphone.",
   "Take your time, tesoro. I am eighty-nine, I have waited longer for worse. He never said much, my Tomás. But he turned the light twice, every night, and that was me told."),
 "bianca": ("A 26 year old Italian woman, a cocktail bartender, speaking English with a light Italian accent. A grown woman's warm, slightly husky mezzo voice, medium-low pitch, cheeky and mischievous, a laugh behind the words, quick and flirty.",
   "Okay, okay, don't tell me what you want. I'll guess! Something sweet at first, then a little dangerous. Mmm, yes. That one I call the second date."),
}
m = Qwen3TTSModel.from_pretrained(os.path.join(MODELS, "Qwen3-TTS-12Hz-1.7B-VoiceDesign"), device_map="cuda:0", dtype=torch.bfloat16, attn_implementation="sdpa")
only = [a for a in sys.argv[1:] if not a.startswith("seed=")] or list(VOICES)
seeds = [int(a[5:]) for a in sys.argv[1:] if a.startswith("seed=")] or [7]
if __name__ == "__main__":
    for v in only:
        for sd in seeds:
            ins, text = VOICES[v]; torch.manual_seed(sd)
            w, sr = m.generate_voice_design(text=[text], instruct=[ins], language=["English"], do_sample=True, temperature=0.8, top_p=1.0, top_k=50, repetition_penalty=1.05)
            sf.write(os.path.join(OUT, f"{v}_s{sd}.wav"), w[0], sr); print(v, sd, f"{len(w[0])/sr:.1f}s", flush=True)
