"""Regression tests for the three EA XML source defects, without changing refs."""
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
from xml.etree import ElementTree as ET

import audit_port as audit


class SourceXmlTest(unittest.TestCase):
    def test_ea_declarations(self):
        repairs = {}
        def root(key):
            return audit.parse_xml(audit.XML / key, repairs).getroot()

        civilian = root("BaseObjects/BaseCivilian.xml").find("{*}GameObject")
        self.assertEqual(civilian.get("id"), "BaseCivilian")
        self.assertEqual(civilian.get("inheritFrom"), "BaseObject")
        self.assertEqual(civilian.find("{*}ArmorSet").get("Armor"), "NoArmor")
        structure = root("Templates/Structure.xml").find("{*}GameObject")
        self.assertEqual(structure.get("id"), "StructureName")
        shape = structure.find("{*}Geometry/{*}Shape")
        self.assertEqual((shape.get("MajorRadius"), shape.get("Height")), ("50.0", "100.0"))
        self.assertEqual(structure.find("{*}VisionInfo").get("VisionRange"), "100")
        empty = root("Includes/GarrisonableStructureBehaviors.xml")
        self.assertEqual((audit.tag(empty), len(empty)), ("Behaviors", 0))
        self.assertEqual(repairs.keys(), audit.XML_REPAIRS.keys())

    def test_unknown_damage_and_valid_replacement(self):
        key = "BaseObjects/BaseCivilian.xml"
        raw = (audit.XML / key).read_bytes()
        with TemporaryDirectory() as temp, patch.object(audit, "XML", Path(temp)):
            path = Path(temp) / key
            path.parent.mkdir()
            path.write_bytes(raw + b" ")
            with self.assertRaises(ET.ParseError):
                audit.parse_xml(path)
            unknown = Path(temp) / "Other.xml"
            unknown.write_bytes(raw)
            with self.assertRaises(ET.ParseError):
                audit.parse_xml(unknown)
            path.write_bytes(b"<ValidReplacement/>")
            repairs = {}
            self.assertEqual(audit.parse_xml(path, repairs).getroot().tag, "ValidReplacement")
            self.assertFalse(repairs)


if __name__ == "__main__":
    unittest.main()
