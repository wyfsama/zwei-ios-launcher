# SPDX-License-Identifier: GPL-2.0-or-later
import json
import tempfile
import unittest
import zipfile
from pathlib import Path
from PIL import Image
import textures

KEY = "000000001234567812345678"
class TextureTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "ULJM05392"
        (self.source / "new").mkdir(parents=True)
        (self.source / "textures.ini").write_text("[options]\nversion = 1\nhash = xxh64\nignoreAddress = true\n[hashes]\n")
        # Synthetic RGBA test fixture, no game assets.
        im = Image.new("RGBA", (16, 8), (200, 50, 20, 0))
        im.paste((30, 50, 200, 255), (4, 2, 12, 6))
        im.save(self.source / "new" / (KEY + ".png"))
        self.manifest = self.root / "manifest.json"
        self.output = self.root / "pack"

    def tearDown(self):
        self.temp.cleanup()

    def choose(self, **kwargs):
        data=json.loads(self.manifest.read_text())
        data["entries"][0].update(category="character", mode="nearest", scale=2, **kwargs)
        self.manifest.write_text(json.dumps(data))

    def test_scan_defaults_and_no_overwrite(self):
        self.assertEqual(textures.scan(self.source,self.manifest),1)
        with self.assertRaises(FileExistsError):
            textures.scan(self.source,self.manifest)
        with self.assertRaisesRegex(ValueError,"No textures approved"):
            textures.build(self.source,self.manifest,self.output)

    def test_build_and_zip(self):
        textures.scan(self.source,self.manifest)
        self.choose()
        count, size=textures.build(self.source,self.manifest,self.output)
        self.assertEqual((count,size),(1,16*8*4*4))
        with Image.open(self.output/(KEY+".png")) as image:
            self.assertEqual(image.size,(32,16))
            self.assertEqual(image.getpixel((0,0))[3],0)
            self.assertEqual(image.getpixel((12,8)),(30,50,200,255))
        target=self.root/"local-pack.zip"
        self.assertEqual(textures.package(self.output,target),1)
        with zipfile.ZipFile(target) as z:
            self.assertEqual(set(z.namelist()),{"textures.ini",KEY+".png"})
        with self.assertRaises(ValueError):
            textures.build(self.source,self.manifest,self.output)

    def test_modified_input_rejected(self):
        textures.scan(self.source,self.manifest)
        self.choose()
        Image.new("RGBA",(16,8),(0,0,0,255)).save(self.source/"new"/(KEY+".png"))
        with self.assertRaisesRegex(ValueError,"Input changed"):
            textures.build(self.source,self.manifest,self.output)
        self.assertFalse(self.output.exists())

    def test_wrong_ini_rejected(self):
        (self.source/"textures.ini").write_text("[options]\nhash=quick\n")
        with self.assertRaisesRegex(ValueError,"strong"):
            textures.scan(self.source,self.manifest)

    def test_mip_no_base(self):
        (self.source/"new"/(KEY+".png")).rename(self.source/"new"/(KEY+"_1.png"))
        textures.scan(self.source,self.manifest)
        self.choose()
        with self.assertRaisesRegex(ValueError,"base mip"):
            textures.build(self.source,self.manifest,self.output)

    def test_no_in_place(self):
        textures.scan(self.source,self.manifest)
        self.choose()
        with self.assertRaisesRegex(ValueError,"outside"):
            textures.build(self.source,self.manifest,self.source/"pack")

    def test_lanczos_alpha(self):
        textures.scan(self.source,self.manifest)
        data=json.loads(self.manifest.read_text())
        data["entries"][0].update(category="map",mode="lanczos",scale=3)
        self.manifest.write_text(json.dumps(data))
        textures.build(self.source,self.manifest,self.output)
        with Image.open(self.output/(KEY+".png")) as image:
            self.assertEqual(image.size,(48,24))
            self.assertEqual(image.getpixel((0,0))[3],0)
            self.assertGreaterEqual(image.getpixel((24,12))[3],240)

    def test_custom_reviewed_texture(self):
        textures.scan(self.source,self.manifest)
        custom=self.source/"reviewed"/(KEY+".png")
        custom.parent.mkdir()
        Image.new("RGBA",(32,16),(220,30,80,0)).save(custom)
        data=json.loads(self.manifest.read_text())
        data["entries"][0].update(category="item",mode="custom",scale=2,reviewed_sha256=textures.digest(custom))
        self.manifest.write_text(json.dumps(data))
        textures.build(self.source,self.manifest,self.output)
        with Image.open(self.output/(KEY+".png")) as image:
            self.assertEqual(image.size,(32,16))
            self.assertEqual(image.getpixel((0,0))[3],0)

if __name__ == "__main__":
    unittest.main()
