# -*- mode: python ; coding: utf-8 -*-
import os
import re
import sys
from PyInstaller.utils.hooks import collect_submodules, collect_data_files

root = os.path.abspath(os.path.join(SPECPATH, '..'))
ver = re.search(r"ver\s*=\s*'([^']+)'", open(os.path.join(root, 'island', '__init__.py'), encoding='utf-8').read()).group(1)
nums = tuple(int(x) for x in re.match(r'(\d+)\.(\d+)\.(\d+)', ver).groups()) + (0,)

info = None
if sys.platform == 'win32':
    from PyInstaller.utils.win32.versioninfo import VSVersionInfo, FixedFileInfo, StringFileInfo, StringTable, StringStruct, VarFileInfo, VarStruct
    info = VSVersionInfo(
        ffi=FixedFileInfo(filevers=nums, prodvers=nums, mask=0x3F, flags=0x0, OS=0x40004, fileType=0x1, subtype=0x0, date=(0, 0)),
        kids=[
            StringFileInfo([StringTable('040904B0', [
                StringStruct('CompanyName', 'consoleisrealistic'),
                StringStruct('FileDescription', 'DeskHalo'),
                StringStruct('FileVersion', ver),
                StringStruct('InternalName', 'Island'),
                StringStruct('LegalCopyright', 'Copyright (c) 2026 consoleisrealistic. All rights reserved.'),
                StringStruct('OriginalFilename', 'Island.exe'),
                StringStruct('ProductName', 'DeskHalo'),
                StringStruct('ProductVersion', ver)])]),
            VarFileInfo([VarStruct('Translation', [1033, 1200])]),
        ])

hidden = ['island.probe', 'island.fps', 'island.update', 'island.agents.hook', 'island.dll', 'island.curs', 'island.cart', 'island.usage', 'PySide6.QtSvg', 'island.agents.core', 'island.agents.kinds', 'island.mail.core', 'island.lens', 'island.ask', 'island.calc', 'island.link', 'segno', 'pythoncom', 'pywintypes', 'win32com', 'win32com.client', 'wmi', 'comtypes.stream', 'psutil', 'PySide6.QtNetwork']
for pkg in ('winrt', 'pycaw', 'screen_brightness_control', 'holidays'):
    try:
        hidden += collect_submodules(pkg)
    except Exception as e:
        print(f'warning: could not collect {pkg}: {e}')

datas = [(os.path.join(root, 'island', 'qml'), os.path.join('island', 'qml')),
         (os.path.join(root, 'island', 'assets'), os.path.join('island', 'assets'))]
datas += collect_data_files('screen_brightness_control')
datas += collect_data_files('segno')
datas += collect_data_files('holidays')

import PySide6
from PySide6.QtCore import QLibraryInfo
pyside = os.path.dirname(PySide6.__file__)

# The pages are compiled here. Without this Windows compiles them on the first start after every install and update.
import subprocess
import tempfile
gen = next(p for d in (pyside, QLibraryInfo.path(QLibraryInfo.LibraryExecutablesPath)) for p in (os.path.join(d, 'qmlcachegen.exe'), os.path.join(d, 'qmlcachegen')) if os.path.isfile(p))
qdir = os.path.join(root, 'island', 'qml')
made = tempfile.mkdtemp()
for base, _, fs in os.walk(qdir):
    for f in fs:
        if f.endswith(('.qml', '.js')):
            rel = os.path.relpath(os.path.join(base, f), qdir)
            out = os.path.join(made, rel + 'c')
            os.makedirs(os.path.dirname(out), exist_ok=True)
            subprocess.run([gen, '--only-bytecode', '-o', out, os.path.join(base, f)], check=True)
            datas.append((out, os.path.dirname(os.path.join('island', 'qml', rel))))
plugs = QLibraryInfo.path(QLibraryInfo.PluginsPath)
binaries = []
imp = os.path.join(plugs, 'assetimporters')
if os.path.isdir(imp):
    for f in os.listdir(imp):
        binaries.append((os.path.join(imp, f), os.path.join('PySide6', os.path.relpath(imp, pyside))))

a = Analysis(
    [os.path.join(root, 'main.py')],
    pathex=[root],
    binaries=binaries,
    datas=datas,
    hiddenimports=hidden,
    hookspath=[],
    runtime_hooks=[os.path.join(SPECPATH, 'early.py')],
    excludes=['tkinter', 'unittest', 'pydoc', 'test', 'PySide6.QtWebEngineCore', 'PySide6.QtWebEngineWidgets', 'PySide6.Qt3DCore', 'PySide6.QtCharts',
              'PySide6.QtDataVisualization', 'PySide6.QtMultimedia', 'PySide6.QtPdf', 'PySide6.QtSql', 'PySide6.QtTest', 'PySide6.QtDesigner'],
    noarchive=False,
    optimize=1,
)
drop = ('Qt3D', 'Quick3D', 'Qt5Compat', 'QtCharts', 'Charts', 'QtGraphs', 'Graphs', 'DataVisualization', 'QtLocation', 'Location', 'Positioning',
        'Multimedia', 'TextToSpeech', 'QtTest', 'QuickTest', 'Wayland', 'WebEngine', 'WebChannel', 'WebView', 'WebSockets', 'Sensors', 'Scxml', 'StateMachine',
        'RemoteObjects', 'VirtualKeyboard', 'Pdf', 'QuickControls2', 'QuickDialogs2', 'QuickTemplates2', 'LabsAnimation', 'Particles', 'Quick3DXr', 'Quick3DPhysics', 'Quick3DHelpers', 'Quick3DEffects', 'Quick3DGlslParser', 'Quick3DIblBaker', 'Quick3DSpatialAudio', 'SpatialAudio',
        'LocalStorage', 'QuickWidgets', 'Designer', 'Help', 'Bluetooth', 'Nfc', 'SerialPort', 'SerialBus', 'HttpServer', 'Protobuf', 'Grpc', 'Lottie')
qmlkeep = ('QtQml', 'QtQuick/Effects', 'QtQuick/Shapes', 'QtQuick/Window', 'QtQuick/Layouts')


def wanted(dest):
    d = dest.replace('\\', '/')
    if '/qml/' in d:
        rel = d.split('/qml/', 1)[1]
        if rel.startswith('QtQuick/'):
            return rel.count('/') == 1 or rel.startswith(qmlkeep)
        if rel.startswith('QtQuick') or rel.startswith('QtQml'):
            return not any(x in rel for x in drop)
        return False
    return not any(x in os.path.basename(d) for x in drop)


a.binaries = [x for x in a.binaries if wanted(x[0])]
a.datas = [x for x in a.datas if wanted(x[0]) or x[0].startswith('island')]
pyz = PYZ(a.pure)
exe = EXE(
    pyz,
    a.scripts,
    [],
    exclude_binaries=True,
    name='Island',
    debug=False,
    bootloader_ignore_signals=False,
    strip=False,
    upx=False,
    console=False,
    disable_windowed_traceback=False,
    icon=os.path.join(root, 'brand', 'out', 'island.ico'),
    version=info,
    uac_admin=False,
    manifest=os.path.join(SPECPATH, 'island.manifest'),
)
coll = COLLECT(exe, a.binaries, a.datas, strip=False, upx=False, name='Island')
