# -*- coding: utf-8 -*-
"""Menyisipkan tangkapan layar ke Lampiran D laporan praktikum LKM 13.

Cara pakai:
1. Simpan screenshot ke folder:
   D:\\Kuliah\\Semester 5\\MOBILE PROGRAMMING\\LKM\\LKM\\Lampiran\\LKM13
2. Beri nama G01.png, G02.png, ... G12.png (sesuai nomor Gambar di Lampiran D).
3. Jalankan:  python tools/sisipkan_screenshot.py

Skrip mencari paragraf placeholder "[ sisipkan tangkapan layar di sini ]",
membaca nomor gambar dari caption di bawahnya, lalu menyisipkan berkas
G<nn>.<ext> bila tersedia. Berkas DOCX lama dicadangkan sekali sebagai
*_sebelum_gambar.docx, dan PDF dibuat ulang lewat Microsoft Word.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys

from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.shared import Cm

LAPORAN_DEFAULT = (
    r"D:\Kuliah\Semester 5\MOBILE PROGRAMMING\LKM\LKM\Hasil LKM"
    r"\Kelompok_5_LKM_13_Login_Hak_Akses_Pendataan_Mahasiswa.docx"
)
GAMBAR_DEFAULT = (
    r"D:\Kuliah\Semester 5\MOBILE PROGRAMMING\LKM\LKM\Lampiran\LKM13"
)
PLACEHOLDER = "sisipkan tangkapan layar"
EKSTENSI = (".png", ".jpg", ".jpeg")


def cari_berkas(nomor, folder):
    for ext in EKSTENSI:
        kandidat = os.path.join(folder, "G%02d%s" % (nomor, ext))
        if os.path.exists(kandidat):
            return kandidat
    return None


def ukuran(path):
    """Lebar gambar: potret 6 cm, lanskap 12 cm agar dua gambar muat per halaman."""
    try:
        from PIL import Image

        with Image.open(path) as img:
            w, h = img.size
        return Cm(6) if h > w else Cm(12)
    except Exception:
        return Cm(8)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--laporan", default=LAPORAN_DEFAULT)
    parser.add_argument("--gambar", default=GAMBAR_DEFAULT)
    parser.add_argument(
        "--tanpa-pdf", action="store_true", help="jangan buat ulang PDF"
    )
    args = parser.parse_args()

    laporan, folder = args.laporan, args.gambar
    if not os.path.exists(laporan):
        sys.exit("Laporan tidak ditemukan: %s" % laporan)
    if not os.path.isdir(folder):
        os.makedirs(folder)
        print("Folder gambar dibuat:", folder)
        print("Simpan screenshot sebagai G01.png .. G12.png lalu jalankan ulang.")
        return

    doc = Document(laporan)
    paragraf = doc.paragraphs
    dipasang, dilewati = 0, []

    for i, p in enumerate(paragraf):
        if PLACEHOLDER not in p.text:
            continue
        # cari caption "Gambar N." setelah placeholder
        nomor = None
        for j in range(i + 1, min(i + 4, len(paragraf))):
            if paragraf[j].style.name == "Caption":
                m = re.search(r"Gambar\s+(\d+)", paragraf[j].text)
                if m:
                    nomor = int(m.group(1))
                break
        if nomor is None:
            continue

        berkas = cari_berkas(nomor, folder)
        if not berkas:
            dilewati.append(nomor)
            continue

        # ganti teks placeholder dengan gambar
        for r in list(p.runs):
            r._element.getparent().remove(r._element)
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p.paragraph_format.space_before = Cm(0.2)
        p.add_run().add_picture(berkas, width=ukuran(berkas))
        dipasang += 1
        print("Gambar %d  <-  %s" % (nomor, os.path.basename(berkas)))

    if dipasang == 0:
        print("\nTidak ada gambar yang disisipkan.")
        print("Letakkan berkas G01.png .. G12.png di:", folder)
        if dilewati:
            print("Belum ada berkas untuk Gambar:", ", ".join(map(str, dilewati)))
        return

    cadangan = laporan.replace(".docx", "_sebelum_gambar.docx")
    if not os.path.exists(cadangan):
        shutil.copyfile(laporan, cadangan)
        print("Cadangan dibuat:", os.path.basename(cadangan))

    doc.save(laporan)
    print("\n%d gambar disisipkan ke laporan." % dipasang)
    if dilewati:
        print("Masih kosong (belum ada berkas):", ", ".join(map(str, dilewati)))

    if args.tanpa_pdf:
        return

    # buat ulang PDF lewat Microsoft Word
    pdf = os.path.splitext(laporan)[0] + ".pdf"
    ps = (
        "$w = New-Object -ComObject Word.Application; $w.Visible=$false; "
        "$d = $w.Documents.Open('%s',$false,$true); $d.SaveAs('%s',17); "
        "$d.Close($false); $w.Quit()" % (laporan, pdf)
    )
    try:
        subprocess.run(
            ["powershell", "-NoProfile", "-Command", ps],
            check=True,
            capture_output=True,
        )
        print("PDF diperbarui:", os.path.basename(pdf))
    except Exception as e:  # Word tidak tersedia
        print("PDF gagal dibuat otomatis (%s). Buka DOCX lalu Save as PDF." % e)


if __name__ == "__main__":
    main()
