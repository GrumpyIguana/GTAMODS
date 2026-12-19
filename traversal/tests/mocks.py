from pathlib import Path
def sensors(code):
    front=code.index('fn worldRay(')
    start=code.index('fn beginFan(')
    return code[:front]+code[start:].replace('worldRay(', 'this.worldRay(').replace('webRay(', 'this.worldRay(').replace('readShape(', 'this.readShape(')
Path('mockSensors.rhai').write_text(sensors(Path('queries.rhai').read_text()))
