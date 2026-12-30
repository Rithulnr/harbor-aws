"""Offline sanity checks for the template. No AWS calls or system changes."""
import base64
import ipaddress
import pathlib
import subprocess
import unittest

ROOT = pathlib.Path(__file__).parent
PAGE = (ROOT / "index.html").read_bytes()
TEMPLATE = (ROOT / "bootstrap.sh.tftpl").read_text()
SUBNET = str(list(ipaddress.ip_network("10.42.0.0/16").subnets(new_prefix=24))[1])
SCRIPT = (TEMPLATE.replace("${page}", base64.b64encode(PAGE).decode())
          .replace("${subnet}", SUBNET).replace("${region}", "ap-south-1"))


class BootstrapTests(unittest.TestCase):
    def test_size(self):
        self.assertLessEqual(len(SCRIPT.encode()), 16384)

    def test_template(self):
        self.assertNotIn("${", SCRIPT)
        self.assertIn(SUBNET, PAGE.decode())
        self.assertIn(SUBNET, SCRIPT)
        self.assertTrue(SCRIPT.startswith("#!/bin/bash"))

    def test_shell_syntax(self):
        subprocess.run(["bash", "-n"], input=SCRIPT, text=True, check=True)

    def test_page_payload(self):
        encoded = SCRIPT.split(" | base64 -d")[0].split("'")[-2]
        self.assertEqual(base64.b64decode(encoded, validate=True), PAGE)


if __name__ == "__main__":
    unittest.main()
