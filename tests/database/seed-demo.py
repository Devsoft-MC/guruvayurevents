"""Stream the reviewed fictional fixture to psql. Never include account data."""
import csv
import hashlib
import json
import sys
from pathlib import Path

raw = Path("src/GuruvayurEvents.Web/artifacts/local-demo.json").read_bytes()
if hashlib.sha256(raw).hexdigest() != "50e47ce3539c3a3bdd98840714660877cf8ddc659c6ae234a81ca80ceeffb724":
    sys.exit("Local data changed. Review for private data before updating the fixture fingerprint.")
source = json.loads(raw)
fields = {
    "Vendors": "Id Name Service Approved Paused",
    "Rooms": "Id VendorId Property Type Quantity Rate",
    "Stays": "Id RoomId Guest Arrival Departure Rate Status Paid Group Adults Children Total Reference",
    "Requests": "Id Service Customer Day Details Total Status VendorId Paid Group",
}
if [len(source[k]) for k in fields] != [20, 20, 21, 120]:
    sys.exit("Unexpected fixture counts. Review the local demo before importing.")
fixture = {k: [{f: row[f] for f in keys.split()} for row in source[k]]
           for k, keys in fields.items()}
print(r"""\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
    IF current_database() <> 'guruvayurevents_dev' THEN
        RAISE EXCEPTION 'Development database only';
    END IF;
END $$;
CREATE TEMP TABLE fixture(payload jsonb) ON COMMIT DROP;
COPY fixture FROM STDIN WITH (FORMAT csv);""")
csv.writer(sys.stdout, lineterminator="\n").writerow([json.dumps(fixture)])
print(r"\.")
print(Path(__file__).with_name("seed-demo.sql").read_text())
