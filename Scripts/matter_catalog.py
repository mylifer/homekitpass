"""Refresh the offline product index from the CSA Distributed Compliance Ledger."""
import json
from pathlib import Path
from urllib.request import urlopen


def fetch(path, field):
    with urlopen("https://on.dcl.csa-iot.org/dcl/" + path + "?pagination.limit=10000", timeout=60) as response:
        result = json.load(response)
    if result["pagination"].get("next_key"):
        raise ValueError("More pages available; refusing partial catalog")
    return result[field]


def clean(value):
    value = value.strip()
    return "" if value.lower() in {"-", "n/a", "na", "none", "null"} else value


vendors = {v["vendorID"]: clean(v["vendorName"]) for v in fetch("vendorinfo/vendors", "vendorInfo")}
models = {}
for m in fetch("model/models", "model"):
    name = clean(m["productName"]) or clean(m["productLabel"])
    if not name or "test product" in name.lower():
        continue
    models[f"{m['vid']}-{m['pid']}"] = dict(name=name, model=clean(m["partNumber"]), type=m["deviceTypeId"])
target = Path(__file__).resolve().parents[1] / "HomePass" / "MatterCatalog.json"
target.write_text(json.dumps(dict(vendors=vendors, models=models), ensure_ascii=False, indent=1) + "\n")
print(len(vendors), len(models))
