"""Texturen der gescannten Pflanzen packen: <name>_a.webp = Farbe + Freistellung, <name>_n.webp = Normale (RG), Rauheit (B)
Aufruf: python3 tools/echt/texturen.py  ->  assets/echt/"""
import os, sys
import numpy as np, cv2
VEG = os.environ.get('VEG', '/home/claude/veg')
ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'echt')
os.makedirs(ZIEL, exist_ok=True)
L = {  # Name: (Quelle, Anfang der Dateinamen, Freistellung oder None, Größe)
    'schirm': ('jacaranda_tree', 'jacaranda_tree_leaves', '_leaves_alpha', 1024),
    'schirm_ast': ('jacaranda_tree', 'jacaranda_tree_branches', None, 1024),
    'schirm_stamm': ('jacaranda_tree', 'jacaranda_tree_trunk', None, 2048),
    'weide': ('tree_small_02', 'tree_small_02_leaves', '_leaves_alpha', 1024),
    'weide_ast': ('tree_small_02', 'tree_small_02_branch', None, 512),
    'weide_stamm': ('tree_small_02', 'tree_small_02', None, 2048),
    'tanne': ('fir_sapling_medium', 'fir_sapling_medium_twigs', '_twigs_alpha', 1024),
    'tanne_ast': ('fir_sapling_medium', 'fir_sapling_medium_branches', None, 1024),
    'oliv': ('island_tree_02', 'island_tree_02_leaves', '_leaves_alpha', 1024),
    'oliv_ast': ('island_tree_02', 'island_tree_02_branches', None, 1024),
    'oliv_stamm': ('island_tree_02', 'island_tree_02', None, 2048),
    'farn': ('fern_02', 'fern_02', '_Alpha', 1024),
    'gross': ('anthurium_botany_01', 'anthurium_botany_01', '_Alpha', 1024),
    'strauch': ('searsia_lucida', 'searsia_lucida', '_Alpha', 1024),
    'bluete': ('periwinkle_plant', 'periwinkle_plant', '_opacity', 1024),
    'beere': ('shrub_02', 'shrub_02', '_Alpha', 1024),
    'halm': ('grass_medium_02', 'grass_medium_02', '_Alpha', 1024),
    'gras': ('grass_medium_01', 'grass_medium_01', '_Alpha', 1024),
    'kraut1': ('weed_plant_02', 'weed_plant_02', '_Alpha', 512),
    'kraut2': ('flower_ursinia', 'flower_ursinia', '_Alpha', 512),
    'kraut3': ('dandelion_01', 'dandelion_01', '_Alpha', 512),
    'koecher_blatt': ('quiver_tree_01', 'quiver_tree_01_leaf', None, 1024),
    'koecher_stamm': ('quiver_tree_01', 'quiver_tree_01_trunk', None, 1024),
    'koecher2': ('quiver_tree_02', 'quiver_tree_02', None, 2048),
    'dorn': ('wild_rooibos_bush', 'wild_rooibos_bush', '_Alpha', 1024),
    'sukkulente': ('cheiridopsis_succulent', 'cheiridopsis_succulent', '_Alpha', 1024),
    'lila': ('leipoldtia_schultzei', 'leipoldtia_schultzei', None, 1024),
    'klippe1': ('namaqualand_cliff_01', 'namaqualand_cliff_01', None, 2048),
    'klippe2': ('rock_moss_set_01', 'rock_moss_set_01', None, 2048),
    'klippe3': ('namaqualand_boulder_04', 'namaqualand_boulder_04', None, 1024),
    'fels': ('rock_moss_set_02', 'rock_moss_set_02', None, 2048),
}


W = [cv2.IMWRITE_WEBP_QUALITY, 94]


def lade(p, n=None):
    x = cv2.imread(p, cv2.IMREAD_UNCHANGED)
    assert x is not None, p
    if x.dtype == np.uint16:
        x = (x / 257).astype('u1')
    return x if n is None or x.shape[0] == n else cv2.resize(x, (n, n), interpolation=cv2.INTER_AREA)


if __name__ == '__main__':
    for z, (q, a, fr, n) in L.items():
        if sys.argv[1:] and z not in sys.argv[1:]:
            continue
        d = f'{VEG}/mod/{q}/textures/'
        c = lade(d + a + '_diff_2k.jpg')
        if fr:
            al = lade(d + fr + ('.png' if os.path.exists(d + fr + '.png') else '.jpg'))
            al = al if al.ndim == 2 else al[..., 0]
            # Farbe über den Rand hinausziehen, damit beim Verkleinern kein dunkler Saum entsteht
            m = (al > 128).astype('f4')
            f = c.astype('f4') * m[..., None]
            for s in (3, 9, 27, 81):
                w = cv2.GaussianBlur(m, (0, 0), s); g = cv2.GaussianBlur(f, (0, 0), s)
                k = (m < .5) & (w > .02)
                f[k] = g[k] / w[k][:, None]; m[k] = 1
            f[m < .5] = c[al > 128].mean(0)
            c = np.dstack([np.clip(f, 0, 255).astype('u1'), al])
        c = cv2.resize(c, (n, n), interpolation=cv2.INTER_AREA)
        cv2.imwrite(f'{ZIEL}/{z}_a.webp', c, W)
        nm = lade(d + a + '_nor_gl_2k.jpg', n)
        rf = d + a + '_arm_2k.jpg'
        ro = lade(rf, n)[..., 1] if os.path.exists(rf) else (lambda r: r if r.ndim == 2 else r[..., 0])(lade(d + a + '_rough_2k.jpg', n))
        cv2.imwrite(f'{ZIEL}/{z}_n.webp', np.dstack([ro, nm[..., 1], nm[..., 2]]), W)       # BGR: B = Rauheit, G, R
        print(z, c.shape, os.path.getsize(f'{ZIEL}/{z}_a.webp') // 1024, os.path.getsize(f'{ZIEL}/{z}_n.webp') // 1024, 'KB', flush=True)
