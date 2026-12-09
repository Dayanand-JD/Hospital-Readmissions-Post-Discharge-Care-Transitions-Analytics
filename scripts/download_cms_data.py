"""
download_cms_data.py
--------------------
Downloads the latest live CSV datasets directly from the official CMS Provider Data Catalog API:
  1. Hospital Readmissions Reduction Program (9n3s-kdb3)
  2. Unplanned Hospital Visits - Hospital    (632h-zaca)
  3. Hospital General Information            (xubh-q36u)

Usage:
    python scripts/download_cms_data.py --out ./live_data
"""

import argparse
import json
import os
import urllib.request

DATASETS = {
    "9n3s-kdb3": "CMS_HRRP_Readmissions_9n3s-kdb3.csv",
    "632h-zaca": "CMS_Unplanned_Hospital_Visits_632h-zaca.csv",
    "xubh-q36u": "CMS_Hospital_General_Info_xubh-q36u.csv",
}

METADATA_API = "https://data.cms.gov/provider-data/api/1/metastore/schemas/dataset/items/{dataset_id}"


def fetch_csv_url(dataset_id: str) -> str:
    url = METADATA_API.format(dataset_id=dataset_id)
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        meta = json.loads(resp.read().decode("utf-8"))
    for dist in meta.get("distribution", []):
        if dist.get("mediaType") == "text/csv" and dist.get("downloadURL"):
            return dist["downloadURL"]
    raise RuntimeError(f"No CSV downloadURL found in CMS metadata for dataset {dataset_id}")


def download_file(url: str, dest_path: str) -> None:
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=120) as resp, open(dest_path, "wb") as out:
        while True:
            chunk = resp.read(1024 * 256)
            if not chunk:
                break
            out.write(chunk)


def main():
    parser = argparse.ArgumentParser(description="Download live CMS Hospital Readmissions datasets.")
    parser.add_argument("--out", default="./live_data", help="Output directory for downloaded CSVs")
    args = parser.parse_args()

    os.makedirs(args.out, exist_ok=True)
    for ds_id, filename in DATASETS.items():
        print(f"[{ds_id}] Querying CMS Provider Data Catalog metadata...")
        csv_url = fetch_csv_url(ds_id)
        dest = os.path.join(args.out, filename)
        print(f"[{ds_id}] Downloading -> {dest}")
        download_file(csv_url, dest)
        size_mb = os.path.getsize(dest) / (1024 * 1024)
        print(f"[{ds_id}] Done ({size_mb:.2f} MB)\n")


if __name__ == "__main__":
    main()
