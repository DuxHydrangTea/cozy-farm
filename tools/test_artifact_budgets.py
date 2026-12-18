import hashlib
from pathlib import Path
import tempfile
import unittest
from unittest import mock
import zipfile

import package
import qa


class ArtifactBudgetTest(unittest.TestCase):
    def test_png_file_over_budget_rejected_before_contents_are_opened(self):
        expected = (3, 3)
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "oversized.png"
            with path.open("wb") as writer:
                writer.truncate(qa.png_encoded_budget(expected) + 1)
            with mock.patch.object(Path, "open", side_effect=AssertionError("unexpected file read")):
                with self.assertRaisesRegex(qa.QAFailure, "encoded byte budget"):
                    qa.png_payload(path, expected)

    def test_png_working_and_overlarge_viewport(self):
        expected = (3, 3)
        sample = qa.png_fixture(*expected, lambda x, y: (x * 20, y * 30, 0))
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "normal.png"
            path.write_bytes(sample)
            self.assertEqual(qa.read_png_file(path, expected), qa.read_png(sample, expected))
            with self.assertRaisesRegex(qa.QAFailure, "dimensions budget"):
                qa.png_payload(path, (4097, 4096))

    def write_zip(self, root, lengths):
        archive = root / "capture.zip"
        data = {package.NAME: b"x" * lengths[0], package.DOC_NAME: b"y" * lengths[1]}
        with zipfile.ZipFile(archive, "w") as output:
            for key, payload in data.items():
                output.writestr(key, payload)
        return archive, data

    def test_archive_member_checked_before_extraction(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            archive, data = self.write_zip(root, (33, 3))
            limits = {package.NAME: 32, package.DOC_NAME: 32}
            with (mock.patch.object(package, "PORTABLE_LIMITS", limits),
                  mock.patch.object(zipfile.ZipFile, "open", side_effect=AssertionError("unexpected decompression"))):
                with self.assertRaisesRegex(package.PackagingError, "uncompressed byte budget"):
                    package.clean_room_unpack(archive, root, {})
            self.assertEqual(list(root.iterdir()), [archive])

    def test_bounded_unpack_checks_and_publishes_complete_members(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            archive, data = self.write_zip(root, (413, 51))
            hashes = {key: hashlib.sha256(value).hexdigest() for key, value in data.items()}
            _, unpacked = package.clean_room_unpack(archive, root, hashes)
            self.assertEqual({p.name: p.read_bytes() for p in unpacked.iterdir()}, data)
            invalid = dict(hashes)
            invalid[package.NAME] = "0" * 64
            with self.assertRaisesRegex(package.PackagingError, "SHA mismatch"):
                package.clean_room_unpack(archive, root, invalid)
            self.assertEqual(len(list(root.glob("clean-room-*/extracted/" + package.NAME))), 1)


if __name__ == "__main__":
    unittest.main()
