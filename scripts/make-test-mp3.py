#!/usr/bin/env python3
"""Schreibt kleine gültige MP3-Dateien (Stille) mit ID3-Titel, Interpret, BPM und Tonart. Nur für Tests."""
import struct, sys, os

def frame():  # MPEG-1 Layer III, 128 kbit/s, 44,1 kHz, 417 Bytes, Stille
    return b"\xff\xfb\x90\x00" + b"\x00" * 413

def text_frame(fid, text):
    data = b"\x03" + text.encode("utf-8")
    return fid.encode() + struct.pack(">I", len(data)) + b"\x00\x00" + data

def synchsafe(n):
    return bytes([(n >> 21) & 0x7F, (n >> 14) & 0x7F, (n >> 7) & 0x7F, n & 0x7F])

def write(path, title, artist, bpm, key, seconds=100):
    frames = text_frame("TIT2", title) + text_frame("TPE1", artist) + text_frame("TBPM", str(bpm)) + text_frame("TKEY", key)
    tag = b"ID3\x04\x00\x00" + synchsafe(len(frames)) + frames
    with open(path, "wb") as f:
        f.write(tag)
        for _ in range(int(seconds * 38.28)):
            f.write(frame())

if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(os.path.join(out, "Unterordner"), exist_ok=True)
    tracks = [("Night Drive", "Kora", 126, "8A", ""), ("Low Tide", "Mara Voss", 112, "5A", ""),
              ("Concrete Heart", "Ilex", 140, "11B", ""), ("Slow Burn", "Kora", 98, "2A", ""),
              ("Static Bloom", "Nuno", 132, "9A", "Unterordner"), ("Paper Planes", "Mara Voss", 120, "6B", "Unterordner")]
    for title, artist, bpm, key, sub in tracks:
        write(os.path.join(out, sub, title + ".mp3"), title, artist, bpm, key)
