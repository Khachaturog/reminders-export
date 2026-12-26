#!/usr/bin/env python3
"""Generate a Sparkle feed for one immutable GitHub release."""
import argparse
import base64
import datetime
import email.utils
import pathlib
import re
import xml.etree.ElementTree as ET

NAMESPACE = "http://www.andymatuschak.org/xml-namespaces/sparkle"
ET.register_namespace("sparkle", NAMESPACE)
def sp(name):
    return f"{{{NAMESPACE}}}{name}"

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", required=True)
    parser.add_argument("--signature", required=True)
    parser.add_argument("--archive", required=True, type=pathlib.Path)
    parser.add_argument("--output", required=True, type=pathlib.Path)
    args = parser.parse_args()
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", args.version) or not re.fullmatch(r"[1-9][0-9]*", args.build):
        parser.error("Invalid version/build")
    if len(base64.b64decode(args.signature, validate=True)) != 64:
        parser.error("Invalid signature")
    if args.archive.name != f"RemindersExport-{args.version}-macOS.zip" or not args.archive.is_file():
        parser.error("Expected verified release archive")
    rss = ET.Element("rss", {"version": "2.0"})
    channel = ET.SubElement(rss, "channel")
    ET.SubElement(channel, "title").text = "Reminders Export Updates"
    ET.SubElement(channel, "link").text = "https://khachaturog.github.io/reminders-export/"
    ET.SubElement(channel, sp("bundleIdentifier")).text = "org.remindersexport.app"
    item = ET.SubElement(channel, "item")
    ET.SubElement(item, "title").text = f"Reminders Export {args.version}"
    ET.SubElement(item, "pubDate").text = email.utils.format_datetime(datetime.datetime.now(datetime.timezone.utc))
    ET.SubElement(item, sp("version")).text = args.build
    ET.SubElement(item, sp("shortVersionString")).text = args.version
    ET.SubElement(item, sp("minimumSystemVersion")).text = "14.0"
    ET.SubElement(item, "description").text = f"Reminders Export {args.version}. Install the signed update and restart when you are ready."
    ET.SubElement(item, "enclosure", {
        "url": f"https://github.com/Khachaturog/reminders-export/releases/download/v{args.version}/{args.archive.name}",
        "length": str(args.archive.stat().st_size), "type": "application/octet-stream",
        sp("edSignature"): args.signature,
    })
    ET.indent(rss, space="  ")
    ET.ElementTree(rss).write(args.output, encoding="utf-8", xml_declaration=True)

if __name__ == "__main__":
    main()
