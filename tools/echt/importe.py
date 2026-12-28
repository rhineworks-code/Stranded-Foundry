"""Importeinstellungen der gescannten Texturen: im Grafikspeicher komprimiert, mit Mipmaps; Laub behält in der Ferne seine Dichte.
Nach dem ersten Import neuer Dateien aufrufen: python3 tools/echt/importe.py"""
import glob, os, re, cv2
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'echt')
for p in sorted(glob.glob(D + '/*.webp')):
    q = p + '.import'
    if not os.path.exists(q):
        print('noch nicht importiert:', os.path.basename(p)); continue
    s = alt = open(q).read()
    laub = cv2.imread(p, cv2.IMREAD_UNCHANGED).shape[-1] == 4
    for k, v in {'compress/mode': 2, 'mipmaps/generate': 'true', 'detect_3d/compress_to': 0, 'mipmaps/preserve_alpha_test_coverage': str(laub).lower(), 'mipmaps/alpha_test_threshold': 0.45 if laub else 0.5}.items():
        s = re.sub(rf'^{re.escape(k)}=.*$', f'{k}={v}', s, flags=re.M)
    if s != alt:
        open(q, 'w').write(s); print(os.path.basename(p), 'Laub' if laub else '')
