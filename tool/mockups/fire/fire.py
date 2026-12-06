# Flat side profile joystick, stick tipped left, fire trailing right.
BASE = """
M 50 150 L 190 150 Q 204 150 204 164 L 204 176 Q 204 190 190 190 L 50 190 Q 36 190 36 176 L 36 164 Q 36 150 50 150 Z
M 150 150 Q 150 138 162 138 L 174 138 Q 186 138 186 150
M 100 150 Q 102 132 120 132 Q 138 132 140 150
"""
STICK = """
M 113 133 L 92 80 M 127 133 L 106 78
"""
KNOB = """
M 99 79 Q 76 79 76 56 Q 76 33 99 33 Q 122 33 122 56 Q 122 79 99 79 Z
"""
FIRE = """
M 104 34 Q 140 26 168 30 Q 200 32 216 4 Q 220 36 198 48 Q 236 50 264 24 Q 264 60 224 70
Q 260 72 292 56 Q 278 92 228 94 Q 182 98 150 86 Q 130 80 116 74
M 126 48 Q 152 42 172 48 Q 190 48 200 32 Q 202 56 182 62 Q 206 64 226 56 Q 214 78 184 80 Q 152 82 126 66
"""
PATHS=[BASE,STICK,KNOB,FIRE]
def svg():
    d=' '.join(PATHS)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="20 0 290 205" width="870" height="615"><rect x="0" y="0" width="400" height="300" fill="#06121a"/><path d="{d}" fill="none" stroke="#7fe3ff" stroke-width="4" stroke-linejoin="round" stroke-linecap="round"/></svg>'
if __name__=='__main__': open('/tmp/fire/clean.svg','w').write(svg())
