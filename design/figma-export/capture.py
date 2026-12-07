from pathlib import Path
import subprocess
import time

ROOT = Path(__file__).parent
DEVICE = '7D44A321-8F74-4A40-9795-BE96FB2C7F00'
DESTINATIONS = ['welcome', 'pairConnect', 'pairConnecting', 'pairConnected', 'pairNotFound', 'medication', 'timing', 'routine', 'scanChoice', 'roomSuggestion', 'scanReady', 'scanHold', 'scanning', 'scanPaused', 'processing', 'space', 'pinning', 'spotReveal', 'spotChoose', 'placeBottle', 'home', 'homeSkipped']

def sim(*args):
    subprocess.run(['xcrun', 'simctl', *args], check=True, stdout=subprocess.DEVNULL)

def shot(name):
    sim('io', DEVICE, 'screenshot', str(ROOT / 'screenshots' / f'{name}.png'))

for name in DESTINATIONS:
    sim('openurl', DEVICE, f'smartcap://jump/{name}')
    time.sleep(1.5)
    shot(name)
    print(name, flush=True)
    if name == 'scanning':
        for phase in ['floor', 'walls', 'furniture', 'room-complete']:
            time.sleep(2)
            shot(f'scanning-{phase}')

sim('openurl', DEVICE, 'smartcap://tap')
time.sleep(0.3)
shot('bottle-identifying')
time.sleep(0.7)
shot('bottle-unlocking')
time.sleep(2)
shot('bottle-unlocked')
