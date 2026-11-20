#!/usr/bin/env python3
from pathlib import Path
import subprocess,shutil
repo=Path(__file__).resolve().parents[1];out=repo/'build/module-probes';out.mkdir(parents=True,exist_ok=True)
common="""import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:glmap_core/glmap_core.dart';
"""
bodies={
'core':'''GLMapManager.initialize('');
    expect(GLMapManager.maps,isA<List<GLMapInfo>>());''',
'search':'''GLMapManager.initialize('');
    GLMapManager.addAssetDataSet(GLMapInfoDataSet.map,'assets/Montenegro.vm');
    final request=GLSearchRequest(GLSearchRequestType.search,'Podgorica',center:const GLMapGeoPoint(42.4341,19.26));
    final found=await request.startOffline().timeout(const Duration(seconds:20));
    expect(found.length,greaterThan(0));
    found.dispose();
    request.cancel();''',
'route':'''GLMapManager.initialize('');
    const start=GLMapGeoPoint(42.43,19.25),end=GLMapGeoPoint(42.44,19.27);
    final builder=GLRouteBuilder()
      ..addManeuver(GLManeuverType.start,[GLMapPoint.fromGeoPoint(start),GLMapPoint.fromGeoPoint(end)])
      ..setManeuverShortInstruction('Continue')
      ..setManeuverTime(30)
      ..addManeuver(GLManeuverType.destination,[GLMapPoint.fromGeoPoint(end)]);
    final route=builder.build()!;
    builder.dispose();
    expect(route.length,greaterThan(0));
    final tracker=GLRouteTracker(route);
    tracker.updateLocation(start);
    expect(tracker.remainingDistance.isFinite,isTrue);
    tracker.dispose();
    route.dispose();route.dispose();'''
}
for name in ('core','search','route'):
 app=out/name
 if not app.exists():
  subprocess.run(['flutter','create','--platforms','android,ios','--org','software.globus.modules','--project-name',f'probe_{name}','--no-pub',str(app)],check=True,stdout=subprocess.DEVNULL)
 (app/'integration_test').mkdir(exist_ok=True);(app/'assets').mkdir(exist_ok=True)
 mod={'core':'glmap_core','search':'glsearch','route':'glroute'}[name]
 deps=f'  glmap_core:\n    path: {repo}/packages/glmap_core\n'
 if mod!='glmap_core':deps+=f'  {mod}:\n    path: {repo}/packages/{mod}\n'
 (app/'pubspec.yaml').write_text(f'''name: probe_{name}
publish_to: none
environment:
  sdk: ^3.13.3
dependencies:
  flutter:
    sdk: flutter
{deps}dependency_overrides:
  glmap_core:
    path: {repo}/packages/glmap_core
dev_dependencies:
  flutter_test:
    sdk: flutter
  integration_test:
    sdk: flutter
flutter:
  uses-material-design: true
'''+('  assets:\n    - assets/Montenegro.vm\n' if name=='search' else ''))
 if name=='search':shutil.copy2(repo/'example/assets/Montenegro.vm',app/'assets/Montenegro.vm')
 (app/'integration_test/probe_test.dart').write_text(common+(f"import 'package:{mod}/{mod}.dart';\n" if name!='core' else '')+f'''void main() {{
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('{name} works without renderer', (tester) async {{
    {bodies[name]}
  }});
}}
''')
 (app/'lib/main.dart').write_text("import 'package:flutter/widgets.dart';\nvoid main()=>runApp(const SizedBox());\n")
 p=app/'android/build.gradle.kts';text=p.read_text();repoLine='maven { url = uri("https://maven.globus.software/artifactory/libs") }'
 if repoLine not in text:text=text.replace('repositories {','repositories {\n        System.getenv("GLMAP_SDK_DIR")?.let { maven { url = uri(file(it).resolve("maven")) } }\n        '+repoLine,1);p.write_text(text)
 p=app/'android/app/build.gradle.kts';text=p.read_text()
 if 'noCompress' not in text:text=text.replace('android {','android {\n    androidResources { noCompress += listOf("vm", "ttf", "otf") }',1);p.write_text(text)
 p=app/'ios/Runner.xcodeproj/project.pbxproj';text=p.read_text();import re;text=re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 16.4;',text);p.write_text(text)
 subprocess.run(['flutter','pub','get'],cwd=app,check=True,stdout=subprocess.DEVNULL)
 print(app,flush=True)
