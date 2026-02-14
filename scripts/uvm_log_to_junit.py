#!/usr/bin/env python3
"""Convert test_summary.txt (PASS/FAIL lines) to JUnit XML for Jenkins."""

import sys
import os
import xml.etree.ElementTree as ET

def main():
    if len(sys.argv) < 3:
        print(f"Usage: {sys.argv[0]} <test_summary.txt> <output.xml>")
        sys.exit(1)

    summary_file = sys.argv[1]
    output_file  = sys.argv[2]

    testsuite = ET.Element("testsuite", name="counter_uvm", tests="0", failures="0", errors="0")
    tests = 0
    failures = 0

    if os.path.exists(summary_file):
        with open(summary_file, 'r') as f:
            for line in f:
                line = line.strip()
                if not line:
                    continue
                parts = line.split(":", 1)
                if len(parts) != 2:
                    continue
                status = parts[0].strip()
                name   = parts[1].strip()
                tests += 1

                tc = ET.SubElement(testsuite, "testcase", name=name, classname="counter_uvm")
                if status == "FAIL":
                    failures += 1
                    ET.SubElement(tc, "failure", message="UVM test failed", type="UVM_ERROR")

    testsuite.set("tests", str(tests))
    testsuite.set("failures", str(failures))

    tree = ET.ElementTree(testsuite)
    ET.indent(tree, space="  ")
    tree.write(output_file, xml_declaration=True, encoding="utf-8")
    print(f"Generated {output_file}: {tests} tests, {failures} failures")

if __name__ == "__main__":
    main()
