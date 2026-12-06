# v2: upright stick, flames trail from knob, shaft and base.
BASE = """
M 50 150 L 190 150 Q 204 150 204 164 L 204 176 Q 204 190 190 190 L 50 190 Q 36 190 36 176 L 36 164 Q 36 150 50 150 Z
M 54 150 Q 54 138 66 138 L 78 138 Q 90 138 90 150
M 100 150 Q 102 132 120 132 Q 138 132 140 150
"""
STICK = "M 113 133 L 113 77 M 127 133 L 127 77"
KNOB = "M 120 78 Q 98 78 98 56 Q 98 34 120 34 Q 142 34 142 56 Q 142 78 120 78 Z"
FIRE = """
M 132 37 Q 176 22 214 30 Q 240 34 258 8 Q 266 48 234 60
Q 288 62 322 42 Q 328 100 258 116
Q 296 132 326 120 Q 316 162 272 168 Q 240 172 204 170
M 160 94 Q 194 82 220 86 Q 240 88 256 76 Q 250 104 224 114 Q 198 122 180 136
"""
PATHS=[BASE,STICK,KNOB,FIRE]
def svg():
    d=' '.join(PATHS)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="20 0 320 205" width="960" height="615"><rect x="0" y="0" width="400" height="300" fill="#06121a"/><path d="{d}" fill="none" stroke="#7fe3ff" stroke-width="4" stroke-linejoin="round" stroke-linecap="round"/></svg>'
if __name__=='__main__': open('/tmp/fire/clean.svg','w').write(svg())
