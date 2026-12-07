"""Run mood UI checks in an isolated project without changing app signing.

Usage: python3 SmartCapUITests/run.py --device SIMULATOR_UUID
Requires XcodeGen and an installed iOS simulator runtime.
"""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--device', required=True, help='iPhone simulator UUID')
args = parser.parse_args()
root = Path(__file__).resolve().parent.parent
work = Path(tempfile.mkdtemp(prefix='SmartCapMoodVerification-'))

# JSON is accepted as a YAML scalar and preserves paths with spaces.
quote = lambda path: json.dumps(str(path))
(work / 'project.yml').write_text(f'''name: SmartCapMoodVerification
options:
  deploymentTarget:
    iOS: "18.0"
settings:
  base:
    SWIFT_VERSION: "6.0"
    CODE_SIGNING_ALLOWED: NO
targets:
  SmartCap:
    type: application
    platform: iOS
    sources:
      - path: {quote(root / 'SmartCap')}
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: design.prototype.smartcap.moodverification
        INFOPLIST_FILE: {quote(root / 'SmartCap/Info.plist')}
        GENERATE_INFOPLIST_FILE: NO
        TARGETED_DEVICE_FAMILY: "1"
        MARKETING_VERSION: "0.1"
        CURRENT_PROJECT_VERSION: "1"
  MoodUITests:
    type: bundle.ui-testing
    platform: iOS
    sources:
      - path: {quote(root / 'SmartCapUITests')}
        excludes: [run.py]
    dependencies:
      - target: SmartCap
    settings:
      base:
        GENERATE_INFOPLIST_FILE: YES
        PRODUCT_BUNDLE_IDENTIFIER: design.prototype.smartcap.moodverification.tests
schemes:
  SmartCapMoodVerification:
    build:
      targets:
        SmartCap: all
        MoodUITests: [test]
    test:
      targets: [MoodUITests]
''')
subprocess.run(['xcodegen', 'generate', '--spec', str(work / 'project.yml'),
                '--project', str(work)], check=True)
result = work / 'MoodCheckIn.xcresult'
print(f'Test artifacts: {work}', flush=True)
subprocess.run([
    'xcodebuild', '-project', str(work / 'SmartCapMoodVerification.xcodeproj'),
    '-scheme', 'SmartCapMoodVerification',
    '-destination', f'platform=iOS Simulator,id={args.device}',
    '-derivedDataPath', str(work / 'DerivedData'),
    '-resultBundlePath', str(result), 'CODE_SIGNING_ALLOWED=NO', 'test'
], check=True)
