"""Compile the launcher and installer against host stubs. No game files needed."""

import os
from pathlib import Path
import re
import shlex
import subprocess
import tempfile
import unittest


TESTS = Path(__file__).resolve().parent
BUILD = TESTS.parent / os.environ.get("BUILD_DIR", "build")
RETAIL_MODELS = (0, 1, 2, 3, 4, 6, 8, 10)


def compile_test(name, folder):
    binary = folder / name
    subprocess.run([
        *shlex.split(os.environ.get("HOST_CC", "cc")),
        "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror",
        "-I", TESTS / "sdk", "-I", folder,
        TESTS / (name + ".c"), "-lm", "-o", binary,
    ], check=True)
    return binary


class Interpolation(unittest.TestCase):
    def test_synthetic_display_list(self):
        with tempfile.TemporaryDirectory() as work:
            subprocess.run([compile_test("matrices", Path(work))], check=True)


class Launcher(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(temp.cleanup)
        cls.binary = compile_test("start", Path(temp.name))

    def check(self, name, models=RETAIL_MODELS, *, params=2, queries=1, allocs=1,
              installs=1, frees=0):
        for region in ("EU", "US"):
            for model in models:
                # Fresh process per case resets the one-shot module handler.
                with self.subTest(scenario=name, model=model, region=region):
                    args = (name, model, params, queries, allocs, installs, frees, region)
                    subprocess.run([self.binary, *map(str, args)], check=True)

    def test_handler_chain(self):
        for scenario in ("valid", "alias", "no_handler", "unterminated"):
            self.check(scenario)

    def test_unknown_models(self):
        self.check("unsupported", (-1, 5, 7, 9, 11, 99),
                   params=0, queries=0, allocs=0, installs=0)

    def test_game_identity(self):
        for key in ("id", "version"):
            for scenario in (f"missing_{key}", f"empty_{key}", f"oversize_{key}",
                             f"wrong_{key}", f"{key}_suffix"):
                self.check(scenario, params=1 if key == "id" else 2,
                           queries=0, allocs=0, installs=0)

    def test_partition(self):
        for name in ("query_failed", "wrong_base", "small", "large"):
            self.check(name, allocs=0, installs=0)

    def test_allocation(self):
        self.check("allocation_failed", installs=0)
        for name in ("null_block", "wrong_block"):
            self.check(name, installs=0, frees=1)

    def test_arena_ownership(self):
        self.check("wrong_code", frees=1)
        self.check("rolled_back", frees=1)
        self.check("rollback_failed", frees=0)


class Installer(unittest.TestCase):
    def test_packed_payload(self):
        # Substitute checksums for synthetic text in a private copy only.
        header = (BUILD / "payload-v.h").read_text()
        header, count = re.subn(r"static\s+const\s+Range\s+(ranges(?:_us)?)\b",
                                r"static Range \1", header)
        self.assertEqual(count, 2)
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work)
            (folder / "payload-v.h").write_text(header)
            binary = compile_test("loader", folder)
            for region in ("EU", "US"):
                with self.subTest(region=region):
                    subprocess.run([binary, region], check=True)


if __name__ == "__main__":
    unittest.main()
