#!/usr/bin/env python3
"""Check the unified vector-completion bindings and, when supplied, the selected SDK API."""
from pathlib import Path
import json
import os
import re
import subprocess
import tempfile
import zipfile

root = Path(__file__).resolve().parents[1]
android = (root / 'packages/glmap/lib/src/android/bindings.g.dart').read_text()
apple = (root / 'packages/glmap/lib/src/ios/bindings.g.dart').read_text()
assert 'setVectorObjectsWithResult' not in android
assert not re.search(r'setVectorObjectsWithResult|updateCompletion:', apple)
completion = r'Lglobus/glmap/GLMapDrawObject$UpdateCompletion;)V'
for method, argument in (('setVectorObjects', 'GLMapVectorObjectList'), ('setVectorObject', 'GLMapVectorObject')):
    assert f"r'(Lglobus/glmap/{argument};Lglobus/glmap/GLMapVectorCascadeStyle;{completion}'" in android, method
    assert f'"{method}:withStyle:completion:"' in apple, method
print('PASS unified vector completion in the generated bindings')

if os.environ.get('GLMAP_SDK_DIR'):
    sdk = Path(os.environ['GLMAP_SDK_DIR'])
    pin = json.loads((root / 'native-sdk.json').read_text())
    meta = json.loads((sdk / 'sdk.json').read_text())
    assert meta['sourceRevision'] == pin['sourceRevision']
    assert meta['swiftPackageRevision'] == pin['swiftPackageRevision']
    headers = list((sdk / 'ios/GLMap.xcframework').glob('*/GLMap.framework/Headers/GLMapVectorLayer.h'))
    assert headers
    for header in headers:
        source = header.read_text()
        assert 'completion:(GLMapDrawObjectUpdateCompletion' in source and 'updateCompletion:' not in source
    results = list((sdk / 'ios/GLMapCore.xcframework').glob('*/GLMapCore.framework/Headers/GLMapCoreTypes.h'))
    assert results
    for header in results:
        source = header.read_text()
        for state in ('Ready', 'Superseded', 'Cancelled', 'Failed'):
            assert 'GLMapDrawObjectUpdateResult_' + state in source
    with tempfile.TemporaryDirectory() as directory:
        jar = Path(directory) / 'classes.jar'
        with zipfile.ZipFile(next((sdk / 'maven/globus/glmap').rglob('*.aar'))) as archive:
            jar.write_bytes(archive.read('classes.jar'))
        api = subprocess.check_output(['javap', '-classpath', str(jar), 'globus.glmap.GLMapVectorLayer'], text=True)
        assert 'setVectorObjectsWithResult' not in api
        assert 'setVectorObjects(globus.glmap.GLMapVectorObjectList, globus.glmap.GLMapVectorCascadeStyle, globus.glmap.GLMapDrawObject$UpdateCompletion)' in api
        callback = subprocess.check_output(['javap', '-classpath', str(jar), 'globus.glmap.GLMapDrawObject$UpdateCompletion'], text=True)
        assert 'onComplete(int)' in callback
    print('PASS selected Android/Apple SDK APIs and recorded revisions')
