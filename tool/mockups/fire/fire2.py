# v2: upright stick, flames trail from knob, shaft and base.
BASE = """
M 50 150 L 190 150 Q 204 150 204 164 L 204 176 Q 204 190 190 190 L 50 190 Q 36 190 36 176 L 36 164 Q 36 150 50 150 Z
M 54 150 Q 54 138 66 138 L 78 138 Q 90 138 90 150
M 100 150 Q 102 132 120 132 Q 138 132 140 150
"""
STICK = "M 113 133 L 113 77 M 127 133 L 127 77"
KNOB = "M 120 78 Q 98 78 98 56 Q 98 34 120 34 Q 142 34 142 56 Q 142 78 120 78 Z"
FIRE = """
M 132 37 Q 176 22 214 30 Q 240 34 256 8 Q 264 46 232 58 Q 266 58 292 38 Q 294 80 254 92
Q 288 96 318 80 Q 312 120 270 128 Q 300 134 326 124 Q 316 162 272 168 Q 240 172 204 170
M 127 98 Q 160 90 188 96 Q 212 100 228 80
M 140 144 Q 180 134 214 136 Q 240 138 256 120
"""
PATHS=[BASE,STICK,KNOB,FIRE]
def svg():
    d=' '.join(PATHS)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="20 0 320 205" width="960" height="615"><rect x="0" y="0" width="400" height="300" fill="#06121a"/><path d="{d}" fill="none" stroke="#7fe3ff" stroke-width="4" stroke-linejoin="round" stroke-linecap="round"/></svg>'
if __name__=='__main__': open('/tmp/fire/clean.svg','w').write(svg())
