"""Merge the audited BIG exports into the Flutter asset (Python + Shapely 2).

python scripts/import_krb_big.py DIR
DIR/raw contains unmodified big_url responses from the CSV (matched by SHA-256).
DIR/layer10 contains the BIG volcanic manifestations export used for Dieng.
"""

import csv
import hashlib
import json
import sys
from collections import defaultdict
from pathlib import Path

from shapely import get_num_geometries, to_geojson
from shapely.geometry import Point, shape

ROOT = Path(__file__).resolve().parents[1]
ASSET = ROOT / 'packages/ranah_accessibility/assets/geojson/ranah_krb_big_terverifikasi.geojson'
MANIFEST = ROOT / 'docs/sumber_krb_2026-12-17.csv'
DATE = '2026-12-17'
LAYER10_SHA = '16bbe44425f95328269bebaccba7e308b879089f6f65b2f22a311a857f6b67e1'


def check(condition, detail):
    if not condition:
        raise ValueError(detail)


def classes(features, point):
    return {f['properties']['indga'] for f in features if shape(f['geometry']).covers(point)}


def display_geometry(raw, probes):
    original = shape(raw)
    check(original.is_valid and not original.is_empty, 'Invalid BIG geometry')
    # Keep islands, holes and the classification of each reference point intact.
    for tolerance in (0.00005, 0.00001):
        simplified = original.simplify(tolerance, preserve_topology=True)
        obj = json.loads(to_geojson(simplified))
        def rounded(coords):
            if isinstance(coords[0], list):
                return [rounded(part) for part in coords]
            return [round(c, 7) for c in coords]
        obj['coordinates'] = rounded(obj['coordinates'])
        candidate = shape(obj)
        if (candidate.is_valid and candidate.geom_type == original.geom_type
                and get_num_geometries(candidate) == get_num_geometries(original)
                and candidate.boundary.geom_type == original.boundary.geom_type
                and get_num_geometries(candidate.boundary) == get_num_geometries(original.boundary)
                and abs(candidate.area / original.area - 1) < 0.005
                and all(original.covers(pt) == candidate.covers(pt) for pt in probes)):
            return obj
    return raw


def main(folder):
    data = json.loads(ASSET.read_bytes())
    metadata = data['metadata']
    check(all(f['properties']['source_access_date'] in ('2026-10-25', DATE)
              for f in data['features']), 'Unexpected import date; review before merging')
    features = [f for f in data['features'] if f['properties']['source_access_date'] == '2026-10-25']
    check(len(features) == 151, 'Unexpected baseline; review before merging')
    sources = {hashlib.sha256(f.read_bytes()).hexdigest(): f for f in (folder / 'raw').glob('*.geojson')}
    layer10 = (folder / 'layer10').read_bytes()
    check(hashlib.sha256(layer10).hexdigest() == LAYER10_SHA, 'Unexpected layer 10 export')
    dieng = [shape(f['geometry']) for f in json.loads(layer10)['features'] if f['properties']['namobj'] == 'DIENG']
    with MANIFEST.open(encoding='utf-8-sig') as manifest:
        for row in csv.DictReader(manifest):
            if row['nama_ranah'] == 'Hobal':
                continue  # No independent BIG area; do not relabel Ile Werung.
            volcano_id = int(row['id_ranah'])
            name = 'Lewotobi Laki-laki' if volcano_id == 18 else row['nama_ranah']
            raw = json.loads(sources[row['big_sha256']].read_bytes())['features']
            check({f['id'] for f in raw} == set(map(int, row['big_id'].split(';'))), name)
            marker = Point(float(row['lon_magma']), float(row['lat_magma']))
            probes = [marker, Point(float(row['gvp_lon']), float(row['gvp_lat']))]
            if name == 'Dieng':
                check(len(dieng) == 17 and all(classes(raw, pt) for pt in dieng), name)
                probes.extend(dieng)
                basis = 'Kompleks Dieng: 17/17 manifestasi BIG layer 10 di dalam; marker MAGMA di luar.'
            else:
                check(classes(raw, marker) == set(map(int, row['kelas_magma_big'].split(';'))), name)
                basis = f"Titik MAGMA ({marker.y}, {marker.x}) dalam cakupan BIG {row['namobj']}."
            for f in sorted(raw, key=lambda item: item['properties']['indga']):
                props = f['properties']
                check(props['objectid'] == f['id'] and props['namobj'] == row['namobj'], name)
                f['geometry'] = display_geometry(f['geometry'], probes)
                props.update(database_volcano_id=volcano_id, database_volcano_name=name,
                             source_name='BIG Satu Peta, layer 11', source_url=metadata['source_url'],
                             source_access_date=DATE, source_feature_id=f['id'], source_data_year=props['thterbit'],
                             spatial_reference='EPSG:4326', verification_status='VERIFIED_NAME_AND_LOCATION',
                             coordinate_validation_status='terverifikasi', verification_basis=basis,
                             display_generalization='Topology-preserving, tolerance <= 0.00005 degrees')
                features.append(f)
    zones = defaultdict(set)
    for f in features:
        props = f['properties']
        zones[props['database_volcano_id']].add(props['indga'])
    check(len(features) == len({f['id'] for f in features}) == 389, 'Duplicate or missing BIG IDs')
    check(set(zones) == set(range(1, 70)) - {42} and all(z == {1, 2, 3} for z in zones.values()), 'Incomplete coverage')
    metadata.update(access_date=DATE, verified_volcano_count=len(zones),
                    source_name='Badan Informasi Geospasial (BIG), Satu Peta KRB Gunung Api, layer 11',
                    geometry_generalization='See display_generalization on each feature; for display only.')
    data['features'] = features
    output = ASSET.with_suffix('.tmp')
    output.write_bytes((json.dumps(data, ensure_ascii=False, separators=(',', ':')) + '\n').encode())
    output.replace(ASSET)


if __name__ == '__main__':
    main(Path(sys.argv[1]))
