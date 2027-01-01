import json
from pathlib import Path

SEEDS = {
    'Heart': 0, 'Launch': 1, 'Cant': 39, 'Sound': 2, 'Window': 3, 'Lantern': 4,
    'Arch': 5, 'Kite': 6, 'Bridge': 7, 'Spindle': 8, 'Finial': 9, 'Maiden': 10,
    'Beacon': 11, 'West': 12, 'Thunder': 13, 'Rook': 14, 'Crest': 15, 'North': 16,
    'Eagle': 17, 'Scoop': 18, 'Cradle': 19, 'Tide': 20, 'Mast': 21, 'Drift': 22,
    'Spur': 23, 'Fathom': 24, 'Keel': 25
}

BOUGHS = Path(__file__).resolve().parents[1]/'game/assets/sunreach/boughs.json'
STEMS = {
    name: [tuple(knot[:4]) for knot in knots]
    for name,knots in json.loads(BOUGHS.read_text()).items()
}
