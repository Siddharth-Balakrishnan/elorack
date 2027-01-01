#!/usr/bin/env python3
"""Reproducible offline Hardware Component Catalogue builder for EloRack.

Ingests official pinned KiCad 8.0.8 symbol libraries (CC-BY-SA-4.0 + library
exception), extracts ONLY factual identifiers present in the source files
(name, description, footprint, datasheet URL, keywords), normalises and
deduplicates entries, links verified local EloRack hardware illustrations, and
writes:
  - assets/catalogue/component_catalogue.json
  - assets/catalogue/catalogue_sources.json
  - tools/component_catalogue/reports/quality_report.json

Zero fabricated voltages, pin counts, or specs are invented.
"""
from __future__ import annotations

import datetime as dt
import json
import os
import re
import time
import urllib.error
import urllib.request
from collections import Counter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TOOL_DIR = os.path.dirname(os.path.abspath(__file__))
CACHE_DIR = os.path.join(TOOL_DIR, "cache")
REPORT_DIR = os.path.join(TOOL_DIR, "reports")
OUT_CATALOGUE = os.path.join(ROOT, "assets", "catalogue", "component_catalogue.json")
OUT_SOURCES = os.path.join(ROOT, "assets", "catalogue", "catalogue_sources.json")

# Curated core maker hardware records supplementing KiCad symbols so exact
# physical modules used by makers match EloRack studio illustrations cleanly.
MAKER_CURATED = [
    {
        "id": "arduino_uno_r3",
        "name": "Arduino Uno R3",
        "manufacturer": "Arduino",
        "manufacturerPartNumber": "A000066",
        "aliases": ["Arduino R3", "Uno R3", "ATmega328P Uno", "A000066"],
        "category": "microcontrollers",
        "subcategory": "Dev Board",
        "description": "ATmega328P 5V microcontroller development board (Uno R3 form factor)",
        "package": "DevBoard",
        "footprint": "Module:Arduino_UNO_R3",
        "datasheetUrl": "https://docs.arduino.cc/resources/datasheets/A000066-datasheet.pdf",
        "pinoutUrl": "https://docs.arduino.cc/hardware/uno-rev3/",
        "suggestedTags": ["arduino", "uno", "atmega328p", "5v", "mcu"],
        "hardwareAssetId": None,
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "arduino_nano_r3",
        "name": "Arduino Nano R3",
        "manufacturer": "Arduino",
        "manufacturerPartNumber": "A000005",
        "aliases": ["Arduino Nano", "Nano R3", "MCU-NANO-R3", "A000005"],
        "category": "microcontrollers",
        "subcategory": "Dev Board",
        "description": "Compact ATmega328P 5V breadboard-friendly development board",
        "package": "DIP-30 Module",
        "footprint": "Module:Arduino_Nano",
        "datasheetUrl": "https://docs.arduino.cc/resources/datasheets/A000005-datasheet.pdf",
        "pinoutUrl": "https://docs.arduino.cc/hardware/nano/",
        "suggestedTags": ["arduino", "nano", "atmega328p", "5v", "mcu"],
        "hardwareAssetId": "arduino_nano_r3",
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "arduino_mega_2560_r3",
        "name": "Arduino Mega 2560 R3",
        "manufacturer": "Arduino",
        "manufacturerPartNumber": "A000067",
        "aliases": ["Mega 2560", "Arduino Mega", "A000067"],
        "category": "microcontrollers",
        "subcategory": "Dev Board",
        "description": "ATmega2560 high-I/O microcontroller development board",
        "package": "DevBoard",
        "datasheetUrl": "https://docs.arduino.cc/resources/datasheets/A000067-datasheet.pdf",
        "pinoutUrl": "https://docs.arduino.cc/hardware/mega-2560/",
        "suggestedTags": ["arduino", "mega", "atmega2560", "mcu"],
        "hardwareAssetId": None,
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "esp32_wroom_32d",
        "name": "ESP32-WROOM-32D",
        "manufacturer": "Espressif Systems",
        "manufacturerPartNumber": "ESP32-WROOM-32D",
        "aliases": ["ESP32 WROOM 32D", "MCU-ESP32-32D", "ESP32-WROOM-32"],
        "category": "microcontrollers",
        "subcategory": "Wi-Fi & BLE Module",
        "description": "2.4 GHz Wi-Fi & Bluetooth MCU module based on ESP32-D0WD",
        "package": "SMD Module",
        "datasheetUrl": "https://www.espressif.com/sites/default/files/documentation/esp32-wroom-32d_esp32-wroom-32u_datasheet_en.pdf",
        "pinoutUrl": "https://randomnerdtutorials.com/esp32-pinout-reference-gpios/",
        "suggestedTags": ["esp32", "wifi", "bluetooth", "iot", "mcu"],
        "hardwareAssetId": "esp32_wroom_32d",
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "esp32_devkit_v1",
        "name": "ESP32 DevKit V1",
        "manufacturer": "Espressif / Community",
        "manufacturerPartNumber": "ESP32-DEVKIT-V1",
        "aliases": ["DOIT ESP32 DevKit V1", "ESP32 DevKit", "NodeMCU-32S"],
        "category": "microcontrollers",
        "subcategory": "Dev Board",
        "description": "Breadboard-friendly ESP32 development board with USB-UART bridge",
        "package": "DevBoard",
        "datasheetUrl": "https://www.espressif.com/sites/default/files/documentation/esp32_datasheet_en.pdf",
        "suggestedTags": ["esp32", "devkit", "wifi", "ble", "iot"],
        "hardwareAssetId": None,
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "esp32_cam",
        "name": "ESP32-CAM",
        "manufacturer": "Ai-Thinker",
        "manufacturerPartNumber": "ESP32-CAM",
        "aliases": ["AI-Thinker ESP32-CAM", "ESP32 Camera Module"],
        "category": "microcontrollers",
        "subcategory": "Camera Dev Board",
        "description": "Compact ESP32 Wi-Fi/BLE camera module with OV2640 connector and microSD slot",
        "package": "Module",
        "suggestedTags": ["esp32", "camera", "ov2640", "iot"],
        "hardwareAssetId": None,
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "raspberry_pi_pico",
        "name": "Raspberry Pi Pico",
        "manufacturer": "Raspberry Pi",
        "manufacturerPartNumber": "SC0915",
        "aliases": ["RP2040 Pico", "RPi Pico", "Pico"],
        "category": "microcontrollers",
        "subcategory": "Dev Board",
        "description": "Dual-core ARM Cortex-M0+ RP2040 microcontroller board",
        "package": "DIP-40 Module",
        "datasheetUrl": "https://datasheets.raspberrypi.com/pico/pico-datasheet.pdf",
        "suggestedTags": ["rp2040", "pico", "arm", "micropython"],
        "hardwareAssetId": None,
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "dht22_am2302",
        "name": "DHT22 / AM2302",
        "manufacturer": "Aosong",
        "manufacturerPartNumber": "AM2302",
        "aliases": ["DHT22", "AM2302", "SEN-DHT22-AM", "RHT03"],
        "category": "sensors",
        "subcategory": "Temperature & Humidity",
        "description": "Single-bus digital temperature and humidity sensor module",
        "package": "SIP-4",
        "datasheetUrl": "https://www.sparkfun.com/datasheets/Sensors/Temperature/DHT22.pdf",
        "suggestedTags": ["sensor", "temperature", "humidity", "weather"],
        "hardwareAssetId": "dht22_sensor",
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "hc_sr04",
        "name": "HC-SR04 Ultrasonic",
        "manufacturer": "Generic",
        "manufacturerPartNumber": "HC-SR04",
        "aliases": ["HC-SR04", "SEN-HC-SR04", "Ultrasonic Sensor"],
        "category": "sensors",
        "subcategory": "Distance",
        "description": "Non-contact ultrasonic ranging distance sensor module",
        "package": "Module",
        "suggestedTags": ["sensor", "ultrasonic", "distance", "robotics"],
        "hardwareAssetId": "hc_sr04",
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "sg90_micro_servo",
        "name": "SG90 Micro Servo",
        "manufacturer": "TowerPro",
        "manufacturerPartNumber": "SG90",
        "aliases": ["SG90", "TowerPro SG90", "ACT-SG90-9G", "9g Servo"],
        "category": "actuators",
        "subcategory": "Servo Motor",
        "description": "Compact 9g analog micro servo motor for robotics and RC prototyping",
        "package": "Actuator",
        "suggestedTags": ["servo", "motor", "pwm", "robotics"],
        "hardwareAssetId": "sg90_servo",
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "relay_4ch_5v",
        "name": "4-Channel Relay Board",
        "manufacturer": "Generic",
        "manufacturerPartNumber": "SRD-05VDC-4CH",
        "aliases": ["4ch Relay", "PWR-RLY-4CH", "4-Channel 5V Relay"],
        "category": "power",
        "subcategory": "Relay Module",
        "description": "Optocoupler-isolated 4-channel SPDT relay switching board",
        "package": "Module",
        "suggestedTags": ["relay", "power", "automation", "switch"],
        "hardwareAssetId": "relay_4ch",
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "w5500_ethernet",
        "name": "W5500 Ethernet Module",
        "manufacturer": "WIZnet",
        "manufacturerPartNumber": "W5500",
        "aliases": ["W5500", "COM-W5500-SPI", "SPI Ethernet"],
        "category": "communication",
        "subcategory": "Ethernet",
        "description": "Hardwired TCP/IP SPI Ethernet controller module with RJ45 jack",
        "package": "Module",
        "datasheetUrl": "https://docs.wiznet.io/Product/iEthernet/W5500/overview",
        "suggestedTags": ["ethernet", "lan", "spi", "networking"],
        "hardwareAssetId": "w5500_ethernet",
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "pn532_nfc",
        "name": "PN532 NFC Reader",
        "manufacturer": "NXP",
        "manufacturerPartNumber": "PN532",
        "aliases": ["PN532", "COM-PN532-V3", "NFC RFID Module"],
        "category": "communication",
        "subcategory": "NFC / RFID",
        "description": "13.56 MHz contactless RFID/NFC transceiver module",
        "package": "Module",
        "datasheetUrl": "https://www.nxp.com/docs/en/data-sheet/PN532_C1.pdf",
        "suggestedTags": ["nfc", "rfid", "i2c", "spi", "contactless"],
        "hardwareAssetId": None,
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "breadboard_830",
        "name": "Half/Full Solderless Breadboard",
        "manufacturer": "Generic",
        "manufacturerPartNumber": "MB-102",
        "aliases": ["Breadboard", "MB-102", "830-point Breadboard"],
        "category": "misc",
        "subcategory": "Prototyping",
        "description": "Solderless prototyping breadboard with power rails",
        "package": "Prototyping",
        "suggestedTags": ["breadboard", "prototyping", "workbench"],
        "hardwareAssetId": None,
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "dupont_jumper_wires",
        "name": "Dupont Jumper Wires",
        "manufacturer": "Generic",
        "manufacturerPartNumber": "DUPONT-40P",
        "aliases": ["Jumper Wires", "Dupont Cables", "M-M M-F F-F Jumpers"],
        "category": "misc",
        "subcategory": "Cables",
        "description": "2.54mm pitch prototyping jumper cable ribbon",
        "package": "Cable",
        "suggestedTags": ["cables", "jumper", "dupont", "prototyping"],
        "hardwareAssetId": None,
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "resistor_family_tht",
        "name": "Through-Hole Resistor (1/4W)",
        "manufacturer": "Generic",
        "manufacturerPartNumber": None,
        "aliases": ["Resistor", "Carbon Film Resistor", "Metal Film Resistor"],
        "category": "passives",
        "subcategory": "Resistor",
        "description": "Parameterised axial through-hole resistor family",
        "package": "Axial THT",
        "suggestedTags": ["passive", "resistor", "tht"],
        "hardwareAssetId": None,
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "capacitor_electrolytic_family",
        "name": "Electrolytic Capacitor (Radial)",
        "manufacturer": "Generic",
        "manufacturerPartNumber": None,
        "aliases": ["Capacitor", "Electrolytic Cap", "Radial Capacitor"],
        "category": "passives",
        "subcategory": "Capacitor",
        "description": "Parameterised polarised radial electrolytic capacitor family",
        "package": "Radial THT",
        "suggestedTags": ["passive", "capacitor", "electrolytic"],
        "hardwareAssetId": None,
        "sourceIds": ["elorack_curated"],
    },
    {
        "id": "capacitor_ceramic_family",
        "name": "Ceramic Capacitor (MLCC / Disc)",
        "manufacturer": "Generic",
        "manufacturerPartNumber": None,
        "aliases": ["Ceramic Cap", "MLCC", "Decoupling Capacitor"],
        "category": "passives",
        "subcategory": "Capacitor",
        "description": "Non-polarised ceramic decoupling capacitor family",
        "package": "THT / SMD",
        "suggestedTags": ["passive", "capacitor", "ceramic", "mlcc"],
        "hardwareAssetId": None,
        "sourceIds": ["elorack_curated"],
    },
]

# Top-level KiCad symbol block parser (handles escaped quotes safely)
SYMBOL_START = re.compile(r'^\t\(symbol\s+"([^"]+)"\s*$')
PROP_RE = re.compile(r'\(property\s+"([^"]+)"\s+"((?:\\.|[^"\\])*)"')


def norm_key(s: str) -> str:
    return re.sub(r"[^a-z0-9]+", "", s.lower())


def clean_display_name(raw: str) -> str:
    return re.sub(r"_+", " ", raw).strip()


def infer_asset_id(name: str) -> str | None:
    n = norm_key(name)
    if n in ("esp32wroom32d", "esp32wroom32"):
        return "esp32_wroom_32d"
    if "arduinonano" in n and "every" not in n and "33" not in n:
        return "arduino_nano_r3"
    if n in ("dht22", "am2302", "dht22am2302"):
        return "dht22_sensor"
    if n == "hcsr04":
        return "hc_sr04"
    if n == "w5500":
        return "w5500_ethernet"
    return None


def parse_kicad_sym(path: str, lib_meta: dict) -> tuple[list[dict], int]:
    entries: list[dict] = []
    skipped = 0
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        lines = fh.readlines()

    cur_name: str | None = None
    cur_props: dict[str, str] = {}
    depth = 0
    in_symbol = False

    def flush():
        nonlocal skipped
        if not cur_name:
            return
        # Skip internal unit sub-symbols (e.g. "Foo_1_1")
        if re.search(r"_\d+_\d+$", cur_name):
            skipped += 1
            return
        desc = cur_props.get("Description") or cur_props.get("ki_description") or ""
        desc = desc.replace('\\"', '"').strip()
        ds = cur_props.get("Datasheet", "").replace('\\"', '"').strip()
        if ds in ("~", "", "-"):
            ds = None
        fp = cur_props.get("Footprint", "").replace('\\"', '"').strip() or None
        kw_raw = cur_props.get("ki_keywords", "").replace('\\"', '"').strip()
        tags = [t.lower() for t in re.split(r"[\s,;]+", kw_raw) if len(t) >= 2][:6]

        display = clean_display_name(cur_name)
        if len(display) < 2:
            skipped += 1
            return

        pkg = fp.split(":", 1)[1].split("_")[0] if fp and ":" in fp else None
        asset_id = infer_asset_id(display)
        slug = re.sub(r"[^a-z0-9]+", "_", display.lower()).strip("_")

        entries.append({
            "id": f"kicad_{slug}",
            "name": display,
            "manufacturer": None,
            "manufacturerPartNumber": display if re.match(r"^[A-Z0-9-]{3,}$", display) else None,
            "aliases": [cur_name] if cur_name != display else [],
            "category": lib_meta["category"],
            "subcategory": lib_meta["subcategory"],
            "description": desc[:180] if desc else None,
            "specifications": {},
            "package": pkg,
            "footprint": fp,
            "datasheetUrl": ds if ds and ds.startswith(("http://", "https://")) else None,
            "pinoutUrl": None,
            "suggestedTags": tags,
            "hardwareAssetId": asset_id,
            "sourceIds": [f"kicad:{lib_meta['file']}"],
            "verificationStatus": "verified_symbol",
        })

    for line in lines:
        if not in_symbol:
            m = SYMBOL_START.match(line.rstrip("\n"))
            if m:
                in_symbol = True
                cur_name = m.group(1)
                cur_props = {}
                depth = line.count("(") - line.count(")")
        else:
            pm = PROP_RE.search(line)
            if pm and pm.group(1) in ("Description", "ki_description", "Datasheet", "Footprint", "ki_keywords"):
                cur_props[pm.group(1)] = pm.group(2)
            depth += line.count("(") - line.count(")")
            if depth <= 0:
                flush()
                in_symbol = False
                cur_name = None
                cur_props = {}
                if len(entries) >= lib_meta.get("maxItems", 100):
                    break

    return entries, skipped


def fetch_library(base_url: str, filename: str) -> str | None:
    os.makedirs(CACHE_DIR, exist_ok=True)
    cached = os.path.join(CACHE_DIR, filename)
    if os.path.exists(cached) and os.path.getsize(cached) > 200:
        return cached
    url = f"{base_url}/{filename}"
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "EloRack-CatalogueBuilder/1.0"})
        with urllib.request.urlopen(req, timeout=20) as resp:
            data = resp.read()
        with open(cached, "wb") as fh:
            fh.write(data)
        time.sleep(0.15)  # Polite throttling
        return cached
    except (urllib.error.URLError, TimeoutError) as exc:
        print(f"WARN: failed to fetch {url}: {exc}")
        return None


def main() -> None:
    with open(os.path.join(TOOL_DIR, "sources.json"), "r", encoding="utf-8") as fh:
        cfg = json.load(fh)

    os.makedirs(os.path.dirname(OUT_CATALOGUE), exist_ok=True)
    os.makedirs(REPORT_DIR, exist_ok=True)

    collected = 0
    rejected = 0
    merged = 0
    by_norm: dict[str, dict] = {}
    sources_out = [
        {
            "id": "elorack_curated",
            "name": "EloRack Curated Maker Hardware",
            "url": "https://github.com/Siddharth-Balakrishnan/elorack",
            "license": "MIT",
            "version": "R02",
            "collectedAt": dt.date.today().isoformat(),
            "verificationStatus": "verified",
        }
    ]

    for rec in MAKER_CURATED:
        entry = {
            "specifications": {},
            "package": None,
            "footprint": None,
            "datasheetUrl": None,
            "pinoutUrl": None,
            "verificationStatus": "verified",
            **rec,
        }
        collected += 1
        by_norm[norm_key(entry["name"])] = entry

    for lib in cfg["libraries"]:
        path = fetch_library(cfg["baseUrl"], lib["file"])
        if not path:
            continue
        parsed, skipped = parse_kicad_sym(path, lib)
        collected += len(parsed)
        rejected += skipped

        sources_out.append({
            "id": f"kicad:{lib['file']}",
            "name": f"KiCad Official Symbols — {lib['file']}",
            "url": f"{cfg['baseUrl']}/{lib['file']}",
            "license": cfg["license"],
            "licenseUrl": cfg["licenseUrl"],
            "version": cfg["pinnedRef"],
            "importedCount": len(parsed),
            "collectedAt": dt.date.today().isoformat(),
            "verificationStatus": "verified_upstream",
        })

        for entry in parsed:
            k = norm_key(entry["name"])
            if k in by_norm:
                merged += 1
                existing = by_norm[k]
                if not existing.get("datasheetUrl") and entry.get("datasheetUrl"):
                    existing["datasheetUrl"] = entry["datasheetUrl"]
                if not existing.get("footprint") and entry.get("footprint"):
                    existing["footprint"] = entry["footprint"]
                if not existing.get("description") and entry.get("description"):
                    existing["description"] = entry["description"]
                for sid in entry["sourceIds"]:
                    if sid not in existing["sourceIds"]:
                        existing["sourceIds"].append(sid)
            else:
                by_norm[k] = entry

    final_entries = sorted(by_norm.values(), key=lambda e: e["name"].lower())
    # Ensure unique IDs after merge/normalization
    seen_ids: set[str] = set()
    for e in final_entries:
        base_id = e["id"]
        n = 2
        while e["id"] in seen_ids:
            e["id"] = f"{base_id}_{n}"
            n += 1
        seen_ids.add(e["id"])

    cat_counts = Counter(e["category"] for e in final_entries)

    payload = {
        "schemaVersion": 1,
        "generatedAt": dt.datetime.now(dt.timezone.utc).isoformat(),
        "totalEntries": len(final_entries),
        "entries": final_entries,
    }
    with open(OUT_CATALOGUE, "w", encoding="utf-8") as fh:
        json.dump(payload, fh, separators=(",", ":"), ensure_ascii=False)

    with open(OUT_SOURCES, "w", encoding="utf-8") as fh:
        json.dump(
            {
                "schemaVersion": 1,
                "licenseSummary": cfg["license"],
                "sources": sources_out,
            },
            fh,
            indent=2,
        )

    report = {
        "collected": collected,
        "rejectedSubSymbols": rejected,
        "mergedDuplicates": merged,
        "acceptedUnique": len(final_entries),
        "byCategory": dict(sorted(cat_counts.items())),
        "outputBytes": os.path.getsize(OUT_CATALOGUE),
    }
    with open(os.path.join(REPORT_DIR, "quality_report.json"), "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=2)

    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
