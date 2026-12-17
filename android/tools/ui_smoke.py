#!/usr/bin/env python3
"""UI regression on the dedicated Android emulator with debug-only synthetic data. No real vehicle requests."""
from pathlib import Path
import subprocess, xml.etree.ElementTree as ET, re, json
ROOT=Path(__file__).resolve().parents[2]
ADB=Path.home()/'.local/share/chery-android-tools/sdk/platform-tools/adb'
SERIAL='emulator-5554'
OUT=ROOT/'Preview/android-redesign'
OUT.mkdir(parents=True,exist_ok=True)
checks=[]
def adb(*args): return subprocess.check_output([str(ADB),'-s',SERIAL,*args],stderr=subprocess.STDOUT)
def dump():
    adb('shell','uiautomator','dump','/sdcard/chery-ui.xml')
    data=adb('shell','cat','/sdcard/chery-ui.xml')
    (OUT/'latest.xml').write_bytes(data)
    return ET.fromstring(data)
def nodes(): return list(dump().iter('node'))
def find(label,contains=False):
    candidates=[n for n in nodes() if any((label in n.get(k,'')) if contains else (label==n.get(k,'')) for k in ('text','content-desc'))]
    if not candidates: raise AssertionError('Missing control: '+label)
    return next((n for n in candidates if n.get('clickable')=='true'),candidates[0])
def bounds(n): return list(map(int,re.findall(r'\d+',n.get('bounds',''))))
def tap(label,contains=False):
    n=find(label,contains);assert n.get('enabled')=='true',label+' disabled'
    x1,y1,x2,y2=bounds(n);assert x2>x1 and y2>y1
    adb('shell','input','tap',str((x1+x2)//2),str((y1+y2)//2));dump()
def has(label,contains=False):
    try: find(label,contains);return True
    except AssertionError:return False
def screenshot(name): (OUT/(name+'.png')).write_bytes(adb('exec-out','screencap','-p'))
def down_to(label,contains=False):
    for _ in range(5):
        if has(label,contains):return
        dump();adb('shell','input','swipe','540','2050','540','1000','320');dump()
    raise AssertionError('Cannot scroll to '+label)
def home_top():
    dump();adb('shell','input','swipe','540','500','540','2200','400');dump()
def check(name,condition=True):
    assert condition,name
    checks.append(name);print('PASS',name,flush=True)
# Refuse to run against a phone or a release package.
assert SERIAL.startswith('emulator-')
package=adb('shell','dumpsys','package','cn.wfsever.cherycontrol').decode()
assert 'DEBUGGABLE' in package,'Only a debug build may run preview tests'
adb('shell','pm','clear','cn.wfsever.cherycontrol')
adb('shell','am','start','-n','cn.wfsever.cherycontrol/io.github.cherycontrol.MainActivity','--ez','preview','true')
check('Debug preview clearly labelled',has('演示'))
dump();adb('shell','input','swipe','540','450','540','900','450');dump()
check('Pull-to-refresh reads preview state without submitting control',has('演示车况已刷新'))
screenshot('android-home')
tap('已锁车，点击解锁');check('Per-action confirmation',has('确认解锁？'));tap('取消')
check('Cancel leaves original lock state',has('已锁车，点击解锁'))
tap('已锁车，点击解锁');screenshot('android-confirm');tap('确认发送')
check('Final local receipt updates lock state',has('已解锁，点击锁车'))
screenshot('android-receipt')
down_to('空调控制，远程开启与温度调节');tap('空调控制，远程开启与温度调节')
check('Climate detail initially shows saved target',has('24°C') and has('10 分钟'))
tap('增加 5 分钟');check('Duration stepper works',has('15 分钟'))
screenshot('android-climate');tap('开启空调');tap('确认发送')
check('Climate state commits after final receipt',has('空调已开，点按开关 · 长按滑调'))
home_top()
n=find('空调已开，点按开关 · 长按滑调');x1,y1,x2,y2=bounds(n)
adb('shell','input','swipe',str(x1+35),str((y1+y2)//2),str(x2-35),str((y1+y2)//2),'1000');dump()
check('Long press horizontal gesture uses same confirmation',has('确认开启空调？'));tap('取消')
check('Cancelling gesture preserves committed temperature',has('24°C'))
down_to('通风');tap('通风');tap('确认发送');check('Window vent uses correct returned state',has('通风中'))
home_top();tap('瑞虎 8 PRO');check('Vehicle picker opens as sheet',has('选择车辆'));tap('探索 06',True)
check('Vehicle switch shows DTSP',has('DTSP 云端'))
down_to('车辆位置，DTSP 暂不支持位置查询')
check('Unsupported DTSP location stays disabled',find('车辆位置，DTSP 暂不支持位置查询').get('enabled')=='false')
home_top();tap('设置与账号');check('Settings panel opens',has('设置与账号') and has('车控前弹窗确认'))
screenshot('android-settings')
tap('车控前弹窗确认');check('Confirmation preference changes',find('车控前弹窗确认').get('checked')=='false')
tap('关闭');tap('设置与账号');check('Confirmation preference persists',find('车控前弹窗确认').get('checked')=='false')
down_to('诊断模式与日志',True);tap('诊断模式与日志',True)
check('Diagnostics page remains reachable',has('导出脱敏日志'));screenshot('android-diagnostics')
adb('shell','input','keyevent','4');dump();tap('设置与账号');down_to('版本与更新',True);tap('版本与更新',True)
check('Update page remains reachable',has('版本与更新') and has('0.1.5'));screenshot('android-update')
adb('shell','am','force-stop','cn.wfsever.cherycontrol')
adb('shell','am','start','-n','cn.wfsever.cherycontrol/io.github.cherycontrol.MainActivity','--ez','preview_login','true');dump();screenshot('android-login')
check('Segmented login defaults to SMS',has('短信验证码'))
tap('11 位手机号');adb('shell','input','text','00000000000');dump();tap('短信验证码');adb('shell','input','text','001234');dump()
check('Verification code keeps leading zeroes',has('001234'))
adb('shell','input','keyevent','4');dump();tap('密码登录')
check('Switching login method clears secret and preserves phone',has('账号密码') and has('00000000000') and not has('001234'))
tap('验证码登录');check('Cleared secret disables submit',any(n.get('text')=='验证码登录' and n.get('enabled')=='false' for n in nodes()))
log=adb('logcat','-d','-s','AndroidRuntime:E').decode();assert 'FATAL EXCEPTION' not in log,log
(OUT/'smoke-results.json').write_text(json.dumps({'checks':checks,'passed':len(checks),'source':'Android 15 emulator, debug synthetic preview only','real_vehicle_requests':False},ensure_ascii=False,indent=2)+'\n')
print('All',len(checks),'UI checks passed',flush=True)
