"""Build an offline SDK-inclusive HA preview, without account data."""
from pathlib import Path
import ast
import hashlib
import json
import shutil
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parent
SDK = ROOT.parent / 'sdk/chery-vehicle-sdk/python'
OUT = ROOT / 'dist'
OUT.mkdir(exist_ok=True)
with tempfile.TemporaryDirectory() as temporary:
    stage = Path(temporary)
    component = stage / 'custom_components/chery_control'
    shutil.copytree(ROOT / 'custom_components/chery_control', component,
                    ignore=shutil.ignore_patterns('__pycache__', '*.pyc'))
    vendor = component / '_sdk'
    shutil.copytree(SDK / 'src/chery_vehicle_sdk', vendor,
                    ignore=shutil.ignore_patterns('__pycache__', '*.pyc'))
    shutil.copy2(SDK / 'LICENSE', vendor / 'LICENSE')
    for file in vendor.glob('*.py'):
        content = file.read_text().replace("files('chery_vehicle_sdk')", 'files(__package__)').replace('files("chery_vehicle_sdk")', 'files(__package__)')
        file.write_text(content)
    for file in component.glob('*.py'):
        file.write_text(file.read_text().replace('from chery_vehicle_sdk', 'from ._sdk'))
    manifest = json.loads((component / 'manifest.json').read_text())
    manifest['requirements'] = ['requests>=2.31', 'cryptography>=42']
    (component / 'manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+'\n')
    (stage / '安装说明.txt').write_text('''智联车控 HA 测试版 0.1.0（内置 SDK 0.10.1）

1. 解压，把 custom_components/chery_control 整个目录复制到 HA 的 /config/custom_components/ 下。
   最终路径应为 /config/custom_components/chery_control/manifest.json。
2. 重启 Home Assistant。首次加载需联网安装 requests、cryptography 依赖，无需手动安装 SDK。
3. 设置 → 设备与服务 → 添加集成 → 搜索“智联车控”，输入奇瑞手机号、密码。
4. 登录成功后，每辆车显示为独立设备，每五分钟读取云端车况快照。

本版仅支持奇瑞密码登录及状态读取，不提供车控。验证码/滑块登录尚不支持。
保存会话令牌，不保存密码；请保护 HA 配置及备份。
尚未完成真实 HA 安装、真实账号登录及与手机 App 并发会话验证。
若界面未出现集成，先确认目录层级并重启；请提供脱敏后的错误信息以便排查。
卸载：先在 HA 删除集成，再删除目录并重启。
''')
    for file in stage.rglob('*.py'):
        ast.parse(file.read_text(), filename=str(file))
    archive = OUT / 'CheryControl-HA-0.1.0-test.zip'
    with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED) as zipped:
        for file in sorted(stage.rglob('*')):
            if file.is_file(): zipped.write(file, file.relative_to(stage))
    with zipfile.ZipFile(archive) as zipped:
        assert zipped.testzip() is None
        assert 'custom_components/chery_control/_sdk/protocol_defaults.json' in zipped.namelist()
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    archive.with_suffix('.zip.sha256').write_text(f'{digest}  {archive.name}\n')
    print(f'{archive}\n{archive.stat().st_size} bytes\nSHA256 {digest}')
